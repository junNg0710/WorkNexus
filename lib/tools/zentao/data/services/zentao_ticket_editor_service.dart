import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../../core/debug/app_talker.dart';
import '../../../../core/domain/adapters/zentao_ticket_editor.dart';
import '../../../../core/domain/adapters/zentao_ticket_service.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/entities/zentao_ticket_form.dart';
import '../../../../core/domain/value_objects/comment_receipt.dart';
import '../../../../core/domain/value_objects/zentao_ticket_id.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../../../../shared/sync/data/sync_coordinator.dart';
import '../datasources/zentao_client.dart';
import '../models/zentao_ticket_forms.dart';
import '../repositories/zentao_adapter.dart';

/// [ZenTaoTicketEditor] over each account's pooled ZenTao client; a saved bug
/// or task is fetched back and stored, so the board and detail show it.
class ZenTaoTicketEditorService implements ZenTaoTicketEditor {
  const ZenTaoTicketEditorService({
    required this._coordinator,
    required this._ticketService,
  });

  final SyncCoordinator _coordinator;
  final ZenTaoTicketService _ticketService;

  Future<ZenTaoClient?> _client(String accountId) async {
    final raw = await _coordinator.rawClientFor(accountId);
    return raw is ZenTaoClient ? raw : null;
  }

  Future<Result<T>> _run<T>(
    String accountId,
    Future<T> Function(ZenTaoTicketForms forms) run,
  ) async {
    final client = await _client(accountId);
    if (client == null) {
      return const Err(AuthFailure('ZenTao account is not signed in'));
    }
    try {
      return Ok(await run(ZenTaoTicketForms(client)));
    } on Failure catch (failure) {
      return Err(failure);
    } on DioException catch (e) {
      return Err(
        NetworkFailure(e.message ?? 'ZenTao request failed', cause: e),
      );
    } on FormatException catch (e) {
      return Err(ParseFailure('ZenTao sent an unreadable form', cause: e));
    }
  }

  /// Stores ZenTao [type] [id] (just saved) and returns its ticket id.
  ///
  /// The bug or task is already in ZenTao here, so a failed refresh still
  /// answers its id: reporting it as not saved had the user save again and
  /// create it twice. The next sync stores it instead.
  Future<Result<String>> _store(
    String accountId,
    String type,
    String id,
  ) async {
    final client = await _client(accountId);
    final host = Uri.tryParse(client?.baseUrl ?? '')?.host ?? '';
    final stored = await _ticketService.fetchZenTaoTicket(
      host: host,
      type: type,
      id: id,
      accountId: accountId,
    );
    return Ok(switch (stored) {
      Ok(:final value) => value,
      Err() => zenTaoTicketId(accountId, type, id),
    });
  }

  /// [saved] unchanged, unless a create timed out waiting for ZenTao's reply:
  /// the request reached ZenTao, which may well have created it, so saving
  /// again blindly would duplicate it.
  Result<String> _createOutcome(Result<String> saved, String what) =>
      switch (saved) {
        Err(failure: NetworkFailure(:final DioException cause))
            when cause.type == DioExceptionType.receiveTimeout =>
          Err(
            NetworkFailure(
              'ZenTao did not answer in time — the $what may have been '
              'created. Check ZenTao before saving again.',
              cause: cause,
            ),
          ),
        _ => saved,
      };

  @override
  Future<Result<BugForm>> newBugForm(
    String accountId,
    String productId, {
    String? copyOf,
    String? executionId,
    String? taskId,
  }) => _run(
    accountId,
    (f) => f.newBug(
      productId,
      copyOf: copyOf,
      executionId: executionId,
      taskId: taskId,
    ),
  );

  @override
  Future<Result<BugForm>> editBugForm(String accountId, String bugId) =>
      _run(accountId, (f) => f.editBug(bugId));

  @override
  Future<Result<BugFormOptions>> bugOptions(
    String accountId, {
    required String productId,
    String projectId = '0',
    String executionId = '0',
  }) => _run(
    accountId,
    (f) =>
        f.bugOptions(productId, projectId: projectId, executionId: executionId),
  );

  @override
  Future<Result<List<FormOption>>> bugModules(
    String accountId,
    String productId,
  ) => _run(accountId, (f) => f.bugModules(productId));

  @override
  Future<Result<String>> saveBug(
    String accountId,
    BugForm form,
    BugDraft draft, {
    required String uid,
  }) async {
    var saved = await _run(accountId, (f) => f.saveBug(form, draft, uid));
    if (draft.id == null) saved = _createOutcome(saved, 'bug');
    return switch (saved) {
      Ok(:final value) => _store(accountId, 'bug', value),
      Err(:final failure) => Err(failure),
    };
  }

  @override
  Future<Result<TaskForm>> newTaskForm(
    String accountId,
    String executionId, {
    String? parentId,
    String? copyOf,
  }) => _run(
    accountId,
    (f) => f.newTask(executionId, parentId: parentId, copyOf: copyOf),
  );

  @override
  Future<Result<TaskForm>> editTaskForm(String accountId, String taskId) =>
      _run(accountId, (f) => f.editTask(taskId));

  @override
  Future<Result<TaskFormOptions>> taskOptions(
    String accountId,
    String executionId,
  ) => _run(accountId, (f) => f.taskOptions(executionId));

  @override
  Future<Result<String>> saveTask(
    String accountId,
    TaskForm form,
    TaskDraft draft, {
    required String uid,
  }) async {
    var saved = await _run(accountId, (f) => f.saveTask(form, draft, uid));
    if (draft.id == null) saved = _createOutcome(saved, 'task');
    return switch (saved) {
      Ok(:final value) => _store(accountId, 'task', value),
      Err(:final failure) => Err(failure),
    };
  }

  @override
  Future<Result<CommentReceipt>> postCommentWithFiles(
    Ticket ticket,
    String body,
    List<DraftFile> files,
  ) async {
    final adapter = await _coordinator.adapterFor(ticket.accountId);
    if (adapter is! ZenTaoAdapter) {
      return const Err(AuthFailure('ZenTao account is not signed in'));
    }
    final sent = await adapter.postCommentWithFiles(ticket, body, files);
    if (sent case Ok(value: (outcome: CommentOutcome.posted, leftOut: _))) {
      // Posted whether or not it can be shown yet; the next sync stores it.
      try {
        await _coordinator.syncTicketDetail(ticket);
      } on Exception catch (e) {
        appTalker.warning('ZenTao thread not refreshed after a comment: $e');
      }
    }
    return sent;
  }

  @override
  Future<Uint8List?> loadImage(String accountId, String url) async =>
      (await _client(accountId))?.fetchBytes(url);

  @override
  Future<Result<String>> uploadImage(
    String accountId,
    String uid,
    Uint8List bytes,
    String fileName,
  ) => _run(accountId, (f) => f.uploadImage(uid, bytes, fileName));
}

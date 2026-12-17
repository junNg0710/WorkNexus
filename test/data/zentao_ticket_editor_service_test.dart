import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/domain/adapters/zentao_ticket_service.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/entities/zentao_ticket_form.dart';
import 'package:work_nexus/core/domain/value_objects/comment_receipt.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/domain/value_objects/zentao_ticket_id.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/shared/sync/data/sync_coordinator.dart';
import 'package:work_nexus/tools/zentao/data/datasources/zentao_client.dart';
import 'package:work_nexus/tools/zentao/data/repositories/zentao_adapter.dart';
import 'package:work_nexus/tools/zentao/data/services/zentao_ticket_editor_service.dart';

class _MockCoordinator extends Mock implements SyncCoordinator {}

class _MockAdapter extends Mock implements ZenTaoAdapter {}

class _MockTicketService extends Mock implements ZenTaoTicketService {}

/// Answers `/tokens`, then [post] for every classic POST.
class _Fake implements HttpClientAdapter {
  _Fake(this.post);
  final Object Function(RequestOptions) post;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final body = options.path.endsWith('/tokens')
        ? {'token': 't'}
        : post(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

const _bugForm = BugForm(
  draft: BugDraft(product: '4', title: 'Crash'),
  options: BugFormOptions(),
);

const _taskForm = TaskForm(
  draft: TaskDraft(execution: '9', name: 'Login', assignedTo: 'thanh'),
  options: TaskFormOptions(),
);

void main() {
  late _MockCoordinator coordinator;
  late _MockTicketService tickets;

  ZenTaoTicketEditorService service(Object Function(RequestOptions) post) {
    final client = ZenTaoClient(
      baseUrl: 'https://z.example.com/zentao',
      account: 'me',
      password: 'pw',
      dio: Dio()..httpClientAdapter = _Fake(post),
    );
    when(() => coordinator.rawClientFor('zt')).thenAnswer((_) async => client);
    return ZenTaoTicketEditorService(
      coordinator: coordinator,
      ticketService: tickets,
    );
  }

  void refreshAnswers(Result<String> result) => when(
    () => tickets.fetchZenTaoTicket(
      host: any(named: 'host'),
      type: any(named: 'type'),
      id: any(named: 'id'),
      accountId: any(named: 'accountId'),
    ),
  ).thenAnswer((_) async => result);

  setUp(() {
    coordinator = _MockCoordinator();
    tickets = _MockTicketService();
  });

  test('a created bug whose refresh fails is still saved', () async {
    // Reporting it as failed had the user save again: a duplicate bug.
    refreshAnswers(const Err(NetworkFailure('refresh failed')));
    final editor = service((_) => {'result': 'success', 'id': 42});

    final res = await editor.saveBug('zt', _bugForm, _bugForm.draft, uid: 'u');

    expect(res, isA<Ok<String>>());
    expect((res as Ok<String>).value, zenTaoTicketId('zt', 'bug', '42'));
    verify(
      () => tickets.fetchZenTaoTicket(
        host: 'z.example.com',
        type: 'bug',
        id: '42',
        accountId: 'zt',
      ),
    ).called(1);
  });

  test('a created task answers the stored ticket id', () async {
    refreshAnswers(const Ok('stored'));
    final editor = service((_) => {'result': 'success', 'id': 7});

    final res = await editor.saveTask(
      'zt',
      _taskForm,
      _taskForm.draft,
      uid: 'u',
    );

    expect((res as Ok<String>).value, 'stored');
  });

  test('a create timing out warns it may already exist', () async {
    final editor = service(
      (o) => throw DioException(
        requestOptions: o,
        type: DioExceptionType.receiveTimeout,
      ),
    );

    final res = await editor.saveTask(
      'zt',
      _taskForm,
      _taskForm.draft,
      uid: 'u',
    );

    final failure = (res as Err<String>).failure;
    expect(failure, isA<NetworkFailure>());
    expect(failure.message, contains('may have been created'));
    verifyNever(
      () => tickets.fetchZenTaoTicket(
        host: any(named: 'host'),
        type: any(named: 'type'),
        id: any(named: 'id'),
        accountId: any(named: 'accountId'),
      ),
    );
  });

  group('a comment with files', () {
    const bug = Ticket(
      id: 'zt:4302',
      accountId: 'zt',
      projectId: 'zt:P',
      providerType: ProviderType.zentao,
      externalKey: '4302',
      externalType: 'Bug',
      title: 'Crash',
      body: '',
      priority: Priority.medium,
      status: UnifiedStatus.todo,
      providerStatus: 'active',
      sourceHash: 'h',
    );
    final clip = DraftFile(name: 'clip.mp4', bytes: Uint8List(1));

    ZenTaoTicketEditorService editor() => ZenTaoTicketEditorService(
      coordinator: coordinator,
      ticketService: tickets,
    );

    test('is shown once posted, and stays posted when it cannot be', () async {
      final adapter = _MockAdapter();
      when(() => coordinator.adapterFor('zt')).thenAnswer((_) async => adapter);
      when(
        () => coordinator.syncTicketDetail(bug),
      ).thenAnswer((_) async => const Err(NetworkFailure('offline')));
      CommentReceipt receipt = (
        outcome: CommentOutcome.posted,
        leftOut: const [],
      );
      when(
        () => adapter.postCommentWithFiles(bug, 'see', [clip]),
      ).thenAnswer((_) async => Ok(receipt));

      final posted = await editor().postCommentWithFiles(bug, 'see', [clip]);
      expect(posted.valueOrNull?.outcome, CommentOutcome.posted);
      verify(() => coordinator.syncTicketDetail(bug)).called(1);

      receipt = (outcome: CommentOutcome.notPosted, leftOut: const []);
      final not = await editor().postCommentWithFiles(bug, 'see', [clip]);
      expect(not.valueOrNull?.outcome, CommentOutcome.notPosted);
      verifyNever(() => coordinator.syncTicketDetail(bug));
    });

    test('needs the account signed in', () async {
      when(() => coordinator.adapterFor('zt')).thenAnswer((_) async => null);
      final res = await editor().postCommentWithFiles(bug, 'see', [clip]);
      expect(res.failureOrNull, isA<AuthFailure>());
    });
  });
}

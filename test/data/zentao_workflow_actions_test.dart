import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/domain/value_objects/zentao_action.dart';
import 'package:work_nexus/core/domain/value_objects/zentao_task_action_input.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/shared/sync/data/sync_coordinator.dart';
import 'package:work_nexus/tools/zentao/data/datasources/zentao_client.dart';
import 'package:work_nexus/tools/zentao/data/services/zentao_workflow_actions.dart';

class _MockSync extends Mock implements SyncCoordinator {}

/// Answers every ZenTao request with [reply] (a token for `/tokens`).
class _Fake implements HttpClientAdapter {
  _Fake(this.reply);
  final Map<String, Object> reply;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    jsonEncode(options.path.endsWith('/tokens') ? {'token': 't'} : reply),
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

ZenTaoClient _client(Map<String, Object> reply) => ZenTaoClient(
  baseUrl: 'https://z.example.com/zentao',
  account: 'me',
  password: 'pw',
  dio: Dio()..httpClientAdapter = _Fake(reply),
);

const _task = Ticket(
  id: 'zt:12',
  accountId: 'zt',
  projectId: 'zt:P',
  providerType: ProviderType.zentao,
  externalKey: '12',
  externalType: 'Task',
  title: 't',
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.todo,
  providerStatus: 'wait',
  sourceHash: 'h',
);

void main() {
  late _MockSync sync;
  late ZenTaoWorkflowActions actions;

  setUpAll(() {
    registerFallbackValue(_task);
    registerFallbackValue(() async => const Ok<void>(null));
  });

  setUp(() {
    sync = _MockSync();
    actions = ZenTaoWorkflowActions(sync);
    when(
      () => sync.runOptimisticAction(any(), any(), any()),
    ).thenAnswer((_) async => const Ok(null));
  });

  Ticket shown() =>
      verify(
            () => sync.runOptimisticAction(any(), captureAny(), any()),
          ).captured.single
          as Ticket;

  test('each task action shows its outcome at once', () async {
    final expected = {
      ZenTaoTaskAction.start: ('doing', UnifiedStatus.inprogress),
      ZenTaoTaskAction.restart: ('doing', UnifiedStatus.inprogress),
      ZenTaoTaskAction.activate: ('doing', UnifiedStatus.inprogress),
      ZenTaoTaskAction.pause: ('pause', UnifiedStatus.blocked),
      ZenTaoTaskAction.finish: ('done', UnifiedStatus.review),
      ZenTaoTaskAction.close: ('closed', UnifiedStatus.done),
      ZenTaoTaskAction.cancel: ('cancel', UnifiedStatus.done),
    };
    for (final MapEntry(key: action, value: (raw, status))
        in expected.entries) {
      await actions.runTaskAction(
        _task,
        action,
        const ZenTaoTaskActionInput(left: 1),
      );
      final ticket = shown();
      expect(ticket.providerStatus, raw, reason: action.name);
      expect(ticket.status, status, reason: action.name);
    }
  });

  test('closing a bug shows it closed at once', () async {
    final bug = _task.copyWith(externalType: 'Bug', providerStatus: 'resolved');
    await actions.closeBug(bug, comment: 'ok');

    final ticket =
        verify(
              () => sync.runOptimisticAction(any(), captureAny(), any()),
            ).captured.single
            as Ticket;
    expect(ticket.providerStatus, 'closed');
    expect(ticket.status, UnifiedStatus.done);
  });

  test('a deleted ticket leaves the local database', () async {
    when(
      () => sync.rawClientFor('zt'),
    ).thenAnswer((_) async => _client({'message': 'success'}));
    when(() => sync.removeTicket(any())).thenAnswer((_) async {});

    final res = await actions.deleteTicket(_task);

    expect(res.isOk, isTrue);
    verify(() => sync.removeTicket('zt:12')).called(1);
    verifyNever(() => sync.runOptimisticAction(any(), any(), any()));
  });

  test('a refused delete keeps the ticket', () async {
    when(
      () => sync.rawClientFor('zt'),
    ).thenAnswer((_) async => _client({'error': 'no permission'}));

    final res = await actions.deleteTicket(_task);

    expect(res.isOk, isFalse);
    verifyNever(() => sync.removeTicket(any()));
  });

  test('confirm and reopen show their optimistic state', () async {
    await actions.confirmBug(_task, assignee: 'an', comment: 'c');
    final confirmed = shown();
    expect(confirmed.providerStatus, 'active');
    expect(confirmed.assignee, 'an');

    await actions.activateBug(_task, build: '7');
    final activated = shown();
    expect(activated.providerStatus, 'active');
    expect(activated.status, UnifiedStatus.todo);
  });

  test('resolving shows the bug awaiting verification, with its '
      'resolution', () async {
    final bug = _task.copyWith(
      externalType: 'Bug',
      providerStatus: 'active',
      labels: const ['resolution:fixed', 'ui'],
    );
    await actions.resolveBug(bug, resolution: 'postponed');
    final resolved = shown();
    expect(resolved.providerStatus, 'resolved');
    expect(resolved.status, UnifiedStatus.review);
    expect(resolved.labels, ['ui', 'resolution:postponed']);

    await actions.activateBug(resolved);
    expect(shown().labels, ['ui']);
  });
}

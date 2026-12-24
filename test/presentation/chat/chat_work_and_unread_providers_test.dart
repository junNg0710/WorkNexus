import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/repositories/chat_repository.dart';
import 'package:work_nexus/features/chat/domain/usecases/list_chat_work.dart';
import 'package:work_nexus/features/chat/domain/usecases/seek_older_shared.dart';
import 'package:work_nexus/features/chat/domain/value_objects/chat_timeline_extent.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_older_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_unread_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_work_providers.dart';

class _MockRepository extends Mock implements ChatRepository {}

const _thread = (accountId: 'a', chatGid: 'c');

const _zentao = 'https://zt.example.com/zentao';

/// The stored messages with a link: who listens late gets the last ones.
class _Links {
  final _changes = StreamController<List<ChatMessage>>.broadcast();
  List<ChatMessage>? _last;

  void add(List<ChatMessage> messages) => _changes.add(_last = messages);

  Stream<List<ChatMessage>> get stream async* {
    if (_last case final last?) yield last;
    yield* _changes.stream;
  }
}

ChatMessage _message(int id, String text) => ChatMessage(
  accountId: 'a',
  chatGid: 'c',
  gid: 'm$id',
  senderId: 2,
  sentAt: DateTime(2026),
  content: MessageContent.text(text),
  isMine: false,
  serverId: id,
);

void main() {
  late _MockRepository repo;
  late ProviderContainer container;
  late _Links links;
  late bool reachesStart;
  Result<ChatTimelineExtent>? extent;

  setUp(() {
    repo = _MockRepository();
    links = _Links();
    reachesStart = false;
    extent = null;
    when(
      () => repo.watchLinkMessages('a', 'c'),
    ).thenAnswer((_) => links.stream);
    when(() => repo.timelineExtent('a', 'c')).thenAnswer(
      (_) async =>
          extent ??
          Ok(
            ChatTimelineExtent(
              count: 3,
              oldestServerId: 1,
              reachesStart: reachesStart,
            ),
          ),
    );
    when(
      () => repo.watchMessages(
        'a',
        'c',
        limit: any(named: 'limit'),
        reactions: any(named: 'reactions'),
      ),
    ).thenAnswer(
      (_) => Stream.value([
        _message(1, 'hi'),
        _message(2, 'https://zt.example.com/zentao/bug-view-6466.html'),
        _message(3, 'ok'),
      ]),
    );
    when(
      () => repo.watchMessagesInRange(
        'a',
        'c',
        fromIndex: any(named: 'fromIndex'),
        toIndex: any(named: 'toIndex'),
        reactions: any(named: 'reactions'),
      ),
    ).thenAnswer((_) => Stream.value([_message(1, 'hi')]));
    container = ProviderContainer(
      overrides: [
        chatRepositoryProvider.overrideWithValue(repo),
        chatReactionsOnProvider.overrideWithValue(false),
      ],
    );
    addTearDown(container.dispose);
  });

  Future<void> listen() async {
    container
      ..listen(chatWorkKindProvider(_thread), (_, _) {})
      ..listen(chatHasOlderProvider(_thread), (_, _) {});
    await pumpEventQueue();
  }

  ChatWorkKind? kind() => container.read(chatWorkKindProvider(_thread));

  test('the Work tab opens on the first kind there is any of, and stays '
      'there as more comes in', () async {
    await listen();
    expect(kind(), isNull);

    links.add([_message(2, '$_zentao/bug-view-6466.html')]);
    await pumpEventQueue();
    expect(kind(), ChatWorkKind.bug);

    // Tasks come first, but the tab is already on the bugs.
    links.add([
      _message(1, '$_zentao/task-view-311.html'),
      _message(2, '$_zentao/bug-view-6466.html'),
    ]);
    await pumpEventQueue();
    expect(kind(), ChatWorkKind.bug);

    container
        .read(chatWorkKindProvider(_thread).notifier)
        .pick(ChatWorkKind.task);
    expect(kind(), ChatWorkKind.task);
  });

  test('counts may still grow until the start of the chat is stored', () async {
    await listen();
    expect(container.read(chatHasOlderProvider(_thread)), isTrue);

    links.add(const []);
    reachesStart = true;
    final result = await container
        .read(chatOlderProvider(_thread).notifier)
        .seek(const SharedWork(ChatWorkKind.bug));
    expect(result.isOk, isTrue);
    expect(container.read(chatHasOlderProvider(_thread)), isFalse);
    expect(container.read(chatOlderProvider(_thread)).atStart, isTrue);
  });

  test('a search that fails can be tried again', () async {
    await listen();
    links.add(const []);
    extent = const Err(StorageFailure('disk'));
    final result = await container
        .read(chatOlderProvider(_thread).notifier)
        .seek(const SharedWork(ChatWorkKind.bug));
    expect(result.failureOrNull, isA<StorageFailure>());
    final state = container.read(chatOlderProvider(_thread));
    expect((state.seeking, state.atStart, state.failed), (false, false, true));
  });

  test(
    'the first unread message is found in the store, not on screen',
    () async {
      container.listen(chatFirstUnreadProvider(_thread), (_, _) {});
      final controller = container.read(
        chatFirstUnreadProvider(_thread).notifier,
      );

      await controller.find(0);
      expect(container.read(chatFirstUnreadProvider(_thread)), isNull);

      await controller.find(2);
      expect(container.read(chatFirstUnreadProvider(_thread)), 'm2');
    },
  );
}

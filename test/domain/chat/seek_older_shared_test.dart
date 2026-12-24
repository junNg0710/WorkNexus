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

class _MockRepository extends Mock implements ChatRepository {}

const _zentao = 'https://zt.example.com/zentao';

ChatMessage _message(MessageContent content) => ChatMessage(
  accountId: 'a',
  chatGid: 'c',
  gid: 'm${content.hashCode}',
  senderId: 2,
  sentAt: DateTime(2026),
  content: content,
  isMine: false,
);

ChatMessage _link(String path) =>
    _message(MessageContent.text('$_zentao/$path.html'));

ChatMessage _image(String name) =>
    _message(MessageContent.image(fileId: 1, name: name, size: 1, time: 0));

const _pdf = MessageContent.file(fileId: 2, name: 'a.pdf', size: 1, time: 0);

void main() {
  late _MockRepository repo;
  late List<ChatMessage> stored;

  /// Each page brings its messages; after the last one is the chat's start.
  late List<List<ChatMessage>> older;
  late int asked;

  setUp(() {
    repo = _MockRepository();
    stored = [];
    older = [];
    asked = 0;
    when(
      () => repo.watchLinkMessages('a', 'c'),
    ).thenAnswer((_) => Stream.value([...stored]));
    when(
      () => repo.watchAttachments('a', 'c'),
    ).thenAnswer((_) => Stream.value([...stored]));
    when(() => repo.timelineExtent('a', 'c')).thenAnswer(
      (_) async => Ok(
        ChatTimelineExtent(
          count: 1,
          oldestServerId: 1000 - asked,
          reachesStart: asked == older.length,
        ),
      ),
    );
    when(
      () => repo.loadOlderMessages(
        'a',
        'c',
        beforeServerId: any(named: 'beforeServerId'),
        pageSize: any(named: 'pageSize'),
      ),
    ).thenAnswer((_) async {
      stored.insertAll(0, older[asked++]);
      return const Ok(100);
    });
  });

  Future<bool?> seek(ChatShared wanted, {int maxPages = 8}) async {
    final result = await SeekOlderShared(repo, maxPages: maxPages)(
      'a',
      'c',
      wanted,
    );
    return result.valueOrNull;
  }

  test('reads on past what is not wanted until it finds some', () async {
    stored = [_link('bug-view-1')];
    older = [
      [_link('task-view-5')],
      // Already listed: naming it again adds nothing.
      [_link('bug-view-1')],
      [_link('bug-view-2')],
      [_link('bug-view-3')],
    ];
    expect(await seek(const SharedWork(ChatWorkKind.bug)), isFalse);
    expect(asked, 3);
  });

  test('tells photos from other files, and leaves stickers out', () async {
    older = [
      [_message(_pdf)],
      [_image('001.webp')],
      [_image('photo.png')],
      [],
    ];
    expect(await seek(const SharedMedia()), isFalse);
    expect(asked, 3);

    stored = [];
    asked = 0;
    expect(await seek(const SharedFiles()), isFalse);
    expect(asked, 1);
  });

  test('says when the start of the chat is reached', () async {
    older = [[], []];
    expect(await seek(const SharedFiles()), isTrue);
    expect(asked, 2);
  });

  test('gives up for now after its last page', () async {
    older = [[], [], [], []];
    expect(await seek(const SharedFiles(), maxPages: 2), isFalse);
    expect(asked, 2);
  });

  test('finds work of any kind, or links other than work', () async {
    older = [
      [_link('story-view-3')],
      [_link('task-view-5')],
      [_link('bug-view-2')],
    ];
    expect(await seek(const SharedWork()), isFalse);
    expect(asked, 2);

    stored = [];
    asked = 0;
    expect(await seek(const SharedLinks()), isFalse);
    expect(asked, 1);
  });

  test('tells of each page, and ends when told to', () async {
    older = [[], [], []];
    Future<int> pagesWhile(bool Function(int page) goOn) async {
      asked = 0;
      var pages = 0;
      final result = await SeekOlderShared(repo, maxPages: 2)(
        'a',
        'c',
        const SharedFiles(),
        onPage: () => goOn(++pages),
      );
      expect(result.valueOrNull, isFalse);
      return pages;
    }

    expect(await pagesWhile((_) => true), 2);
    expect(await pagesWhile((page) => false), 1);
    expect(asked, 1);
  });

  test('a failure comes back as one, also from the stored messages', () async {
    older = [[], []];
    when(
      () => repo.timelineExtent('a', 'c'),
    ).thenAnswer((_) async => const Err(StorageFailure('disk')));
    expect(
      (await SeekOlderShared(repo)(
        'a',
        'c',
        const SharedFiles(),
      )).failureOrNull,
      isA<StorageFailure>(),
    );

    when(
      () => repo.watchAttachments('a', 'c'),
    ).thenAnswer((_) => Stream.error(Exception('database is locked')));
    expect(
      (await SeekOlderShared(repo)(
        'a',
        'c',
        const SharedFiles(),
      )).failureOrNull,
      isA<StorageFailure>(),
    );
  });
}

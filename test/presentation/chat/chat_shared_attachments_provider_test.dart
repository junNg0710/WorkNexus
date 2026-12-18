import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_sticker.dart';
import 'package:work_nexus/features/chat/domain/repositories/chat_media_stickers_preference.dart';
import 'package:work_nexus/features/chat/domain/repositories/chat_repository.dart';
import 'package:work_nexus/features/chat/domain/repositories/sticker_repository.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_media_stickers_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_shared_attachments_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/sticker_providers.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_shared_files.dart';

class _Chats extends Mock implements ChatRepository {}

class _Stickers extends Mock implements StickerRepository {}

class _Preference extends Mock implements ChatMediaStickersPreference {}

const ChatThreadKey _thread = (accountId: 'acc', chatGid: 'g1');

const _library = [
  ChatSticker(
    id: 'assets/stickers/WorkNexus/ko_can_biet.png',
    pack: 'WorkNexus',
    name: 'ko_can_biet.png',
    location: 'assets/stickers/WorkNexus/ko_can_biet.png',
  ),
  ChatSticker(
    id: '/stickers/1781680839_IMG_3403.JPG',
    pack: '',
    name: 'IMG_3403.JPG',
    location: '/stickers/1781680839_IMG_3403.JPG',
    custom: true,
  ),
];

ChatMessage _message(String gid, MessageContent content) => ChatMessage(
  accountId: 'acc',
  gid: gid,
  chatGid: 'g1',
  senderId: 1,
  sentAt: DateTime(2026, 12, 4),
  content: content,
  isMine: false,
);

ChatMessage _image(String gid, String name) => _message(
  gid,
  MessageContent.image(fileId: 1, name: name, size: 22019, time: 1),
);

void main() {
  late _Chats chats;
  late _Stickers stickers;
  late _Preference preference;

  final attachments = [
    _image('a', 'Screenshot 2026-12-04.png'),
    _image('b', 'wn-sticker_cam_on.png'),
    // A Pepe or Telegram sticker sent before stickers were marked.
    _image('c', '009.webp'),
    // A bundled sticker from before the set was redrawn.
    _image('d', 'ko_can_biet.png'),
    // A photo named like one of the user's own stickers.
    _image('e', 'IMG_3403.JPG'),
    _image('f', 'worknexus-thayvo-v1.png'),
    _message(
      'g',
      const MessageContent.file(
        fileId: 2,
        name: 'report.pdf',
        size: 4000,
        time: 1,
      ),
    ),
  ];

  setUp(() {
    chats = _Chats();
    stickers = _Stickers();
    when(
      () => chats.watchAttachments('acc', 'g1'),
    ).thenAnswer((_) => Stream.value(attachments));
    when(stickers.stickers).thenAnswer((_) async => const Ok(_library));
    preference = _Preference();
    when(preference.isShown).thenAnswer((_) async => const Ok(false));
    when(
      () => preference.setShown(any()),
    ).thenAnswer((_) async => const Ok(null));
  });

  ProviderContainer container({bool stickersMissing = false}) {
    final c = ProviderContainer(
      overrides: [
        chatRepositoryProvider.overrideWithValue(chats),
        chatMediaStickersPreferenceProvider.overrideWithValue(preference),
        if (stickersMissing)
          stickerRepositoryProvider.overrideWith(
            (ref) => throw StateError('No sticker repository'),
          )
        else
          stickerRepositoryProvider.overrideWithValue(stickers),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  /// The shared list once it has loaded.
  Future<List<ChatMessage>> shared(ProviderContainer c) async {
    final done = Completer<List<ChatMessage>>();
    final sub = c.listen(chatSharedAttachmentsProvider(_thread), (_, next) {
      if (next case AsyncData(:final value) when !done.isCompleted) {
        done.complete(value);
      }
    }, fireImmediately: true);
    addTearDown(sub.close);
    return done.future.timeout(const Duration(seconds: 5));
  }

  List<String> mediaOf(List<ChatMessage> all) =>
      splitChatAttachments(all).media.map((m) => m.gid).toList();

  test('"Photos & videos" counts no stickers; files stay', () async {
    final all = await shared(container());

    expect(mediaOf(all), ['a', 'e']);
    expect(splitChatAttachments(all).files.map((m) => m.gid), ['g']);
  });

  test('an unreadable sticker library leaves only the bundled names '
      'unknown', () async {
    when(stickers.stickers).thenAnswer(
      (_) async => const Err(StorageFailure('Could not list stickers')),
    );

    expect(mediaOf(await shared(container())), ['a', 'd', 'e']);
  });

  test('a sticker library that fails to load never fails the list', () async {
    expect(mediaOf(await shared(container(stickersMissing: true))), [
      'a',
      'd',
      'e',
    ]);
  });

  test('shown stickers count among the photos', () async {
    when(preference.isShown).thenAnswer((_) async => const Ok(true));

    expect(mediaOf(await shared(container())), ['a', 'b', 'c', 'd', 'e', 'f']);
  });

  test('showing and hiding stickers updates the list at once', () async {
    final c = container();
    List<String> media() =>
        mediaOf(c.read(chatSharedAttachmentsProvider(_thread)).value ?? []);
    await shared(c);
    expect(media(), ['a', 'e']);

    await c.read(chatMediaShowsStickersProvider.notifier).setShown(true);
    expect(media(), ['a', 'b', 'c', 'd', 'e', 'f']);

    await c.read(chatMediaShowsStickersProvider.notifier).setShown(false);
    expect(media(), ['a', 'e']);
    verify(() => preference.setShown(true)).called(1);
  });
}

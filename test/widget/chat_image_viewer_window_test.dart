import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/repositories/chat_media_stickers_preference.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_media_stickers_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_shared_attachments_providers.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_image_viewer.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_media_viewer_frame.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

class _Preference extends Mock implements ChatMediaStickersPreference {}

/// A 1×1 PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

ImageContent _image(int id) =>
    MessageContent.image(
          fileId: id,
          name: 'photo-$id.png',
          size: 1000,
          time: 0,
          width: 800,
          height: 600,
        )
        as ImageContent;

/// The images as a chat's shared photos, for the strip and "view in chat".
ChatMessage _sent(int id) => ChatMessage(
  accountId: 'acc',
  gid: 'm$id',
  serverId: id,
  chatGid: 'g1',
  senderId: 2,
  isMine: false,
  sentAt: DateTime(2026, 11, 1, 9, id),
  content: _image(id),
);

const _room = Size(1600, 1000);

void main() {
  late ProviderContainer container;

  setUp(() {
    final stickers = _Preference();
    when(stickers.isShown).thenAnswer((_) async => const Ok(false));
    container = ProviderContainer(
      overrides: [
        chatMediaStickersPreferenceProvider.overrideWithValue(stickers),
        chatAttachmentProvider.overrideWith((ref, key) async => Ok(_png)),
        chatDownloadProgressProvider.overrideWith(
          (ref, key) => const Stream<double>.empty(),
        ),
        chatSharedAttachmentsProvider.overrideWith(
          (ref, key) => AsyncData([_sent(1), _sent(2)]),
        ),
      ],
    );
  });

  tearDown(() => container.dispose());

  /// A page with a button that opens the viewer on two images, in a window
  /// of [room]; [inChat] opens them from a chat, with its strip.
  Future<void> pumpHost(
    WidgetTester tester, {
    Size room = _room,
    bool inChat = false,
  }) async {
    tester.view.physicalSize = room;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          theme: buildAppTheme(
            variant: AppThemeVariant.light,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => ChatImageViewer.show(
                  context,
                  accountId: 'acc',
                  images: [_image(1), _image(2)],
                  initialIndex: 0,
                  chatGid: inChat ? 'g1' : null,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byType(ChatImageViewer), findsOneWidget);
  }

  Size window(WidgetTester tester) =>
      tester.getSize(find.byKey(const ValueKey('chat-viewer-window')));

  final small = chatViewerWindowSize(_room);

  testWidgets('opens as a smaller window in the middle', (tester) async {
    await pumpHost(tester);
    await open(tester);

    expect(small.width, lessThan(_room.width));
    expect(window(tester), small);
    expect(
      tester.getCenter(find.byKey(const ValueKey('chat-viewer-window'))),
      _room.center(Offset.zero),
    );
  });

  testWidgets('Expand fills the window, Restore makes it smaller again', (
    tester,
  ) async {
    await pumpHost(tester);
    await open(tester);

    await tester.tap(find.byTooltip('Expand'));
    await tester.pumpAndSettle();
    expect(window(tester), _room);

    await tester.tap(find.byTooltip('Restore'));
    await tester.pumpAndSettle();
    expect(window(tester), small);
  });

  testWidgets('the next image opens the way the last one was left', (
    tester,
  ) async {
    await pumpHost(tester);
    await open(tester);
    await tester.tap(find.byTooltip('Expand'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(ChatImageViewer), findsNothing);

    await open(tester);
    expect(window(tester), _room);
  });

  testWidgets('a tap outside the smaller window closes it', (tester) async {
    await pumpHost(tester);
    await open(tester);

    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.byType(ChatImageViewer), findsNothing);
  });

  testWidgets('a drag let go outside does not close it', (tester) async {
    await pumpHost(tester);
    await open(tester);
    final middle = _room.center(Offset.zero);

    // From the picture out past the window's edge.
    final out = await tester.startGesture(
      middle,
      kind: PointerDeviceKind.mouse,
    );
    for (var step = 0; step < 10; step++) {
      await out.moveBy(Offset(0, _room.height / 20));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await out.up();
    await tester.pumpAndSettle();
    expect(find.byType(ChatImageViewer), findsOneWidget);

    // Pressed outside, moved, let go outside.
    final beside = await tester.startGesture(
      const Offset(20, 20),
      kind: PointerDeviceKind.mouse,
    );
    await beside.moveBy(const Offset(40, 30));
    await tester.pump(const Duration(milliseconds: 50));
    await beside.up();
    await tester.pumpAndSettle();
    expect(find.byType(ChatImageViewer), findsOneWidget);
  });

  testWidgets('expanded, there is no outside: a tap there stays in it', (
    tester,
  ) async {
    await pumpHost(tester);
    await open(tester);
    await tester.tap(find.byTooltip('Expand'));
    await tester.pumpAndSettle();

    await tester.tapAt(Offset(20, _room.height - 20));
    await tester.pumpAndSettle();
    expect(find.byType(ChatImageViewer), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(ChatImageViewer), findsNothing);
  });

  // The window's smallest size (680×480) and a middling one: the smaller
  // window's bar, picture and strip fit without overflowing. On macOS, for
  // its desktop-sized buttons.
  for (final room in const [Size(680, 480), Size(900, 650)]) {
    testWidgets('fits a ${room.width.toInt()}×${room.height.toInt()} window', (
      tester,
    ) async {
      await pumpHost(tester, room: room, inChat: true);
      await open(tester);

      expect(tester.takeException(), isNull);
      expect(window(tester), chatViewerWindowSize(room));
      expect(find.byTooltip('Expand'), findsOneWidget);
      expect(find.byTooltip('Close'), findsOneWidget);

      await tester.tap(find.byTooltip('Expand'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(window(tester), room);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  }
}

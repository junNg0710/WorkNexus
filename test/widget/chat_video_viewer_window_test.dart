import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/chat/domain/repositories/chat_media_stickers_preference.dart';
import 'package:work_nexus/features/chat/domain/repositories/chat_repository.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_media_stickers_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_providers.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_image_viewer.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_media_viewer_frame.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_video_dialog.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

class _Chats extends Mock implements ChatRepository {}

class _Preference extends Mock implements ChatMediaStickersPreference {}

/// A 1×1 PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

const _video = FileContent(fileId: 9, name: 'clip.mp4', size: 1000, time: 0);

const _image = ImageContent(
  fileId: 1,
  name: 'photo-1.png',
  size: 1000,
  time: 0,
  width: 800,
  height: 600,
);

const _room = Size(1600, 1000);
const _windowChannel = MethodChannel('window_manager');

/// The video viewer opens as a smaller window like the image viewer, with
/// the same Expand / Restore, one choice for both. The video never plays
/// here (no platform player in tests): it shows that it could not.
void main() {
  late ProviderContainer container;
  late List<String> windowCalls;

  setUp(() {
    final chats = _Chats();
    when(
      () => chats.videoStream('acc', _video),
    ).thenAnswer((_) async => const Err(NetworkFailure('offline')));
    when(
      () => chats.attachmentFile('acc', _video),
    ).thenAnswer((_) async => const Err(NetworkFailure('offline')));
    final stickers = _Preference();
    when(stickers.isShown).thenAnswer((_) async => const Ok(false));
    container = ProviderContainer(
      overrides: [
        chatRepositoryProvider.overrideWithValue(chats),
        chatMediaStickersPreferenceProvider.overrideWithValue(stickers),
        chatAttachmentProvider.overrideWith((ref, key) async => Ok(_png)),
        chatDownloadProgressProvider.overrideWith(
          (ref, key) => const Stream<double>.empty(),
        ),
      ],
    );
    windowCalls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_windowChannel, (call) async {
          windowCalls.add(call.method);
          return call.method == 'isFullScreen' ? false : null;
        });
  });

  tearDown(() {
    container.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_windowChannel, null);
  });

  /// A page with buttons that open the video and a photo.
  Future<void> pumpHost(WidgetTester tester) async {
    tester.view.physicalSize = _room;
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
              builder: (context) => Column(
                children: [
                  TextButton(
                    onPressed: () => ChatVideoDialog.show(
                      context,
                      accountId: 'acc',
                      video: _video,
                    ),
                    child: const Text('Video'),
                  ),
                  TextButton(
                    onPressed: () => ChatImageViewer.show(
                      context,
                      accountId: 'acc',
                      images: [_image],
                      initialIndex: 0,
                    ),
                    child: const Text('Photo'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> open(WidgetTester tester, String which) async {
    await tester.tap(find.text(which));
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(ChatVideoDialog), findsNothing);
    expect(find.byType(ChatImageViewer), findsNothing);
  }

  Size window(WidgetTester tester) =>
      tester.getSize(find.byKey(const ValueKey('chat-viewer-window')));

  final small = chatViewerWindowSize(_room);

  testWidgets('opens as a smaller window in the middle', (tester) async {
    await pumpHost(tester);
    await open(tester, 'Video');

    expect(find.byType(ChatVideoDialog), findsOneWidget);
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
    await open(tester, 'Video');

    await tester.tap(find.byTooltip('Expand'));
    await tester.pumpAndSettle();
    expect(window(tester), _room);

    await tester.tap(find.byTooltip('Restore'));
    await tester.pumpAndSettle();
    expect(window(tester), small);
  });

  testWidgets('one choice for videos and photos', (tester) async {
    await pumpHost(tester);

    // Expanded on a video: the next photo opens filling the window.
    await open(tester, 'Video');
    await tester.tap(find.byTooltip('Expand'));
    await tester.pumpAndSettle();
    await close(tester);
    await open(tester, 'Photo');
    expect(window(tester), _room);

    // Restored on the photo: the next video opens smaller.
    await tester.tap(find.byTooltip('Restore'));
    await tester.pumpAndSettle();
    await close(tester);
    await open(tester, 'Video');
    expect(window(tester), small);
  });

  testWidgets('a tap outside the smaller window closes it', (tester) async {
    await pumpHost(tester);
    await open(tester, 'Video');

    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.byType(ChatVideoDialog), findsNothing);
  });

  testWidgets('a drag let go outside does not close it', (tester) async {
    await pumpHost(tester);
    await open(tester, 'Video');

    final drag = await tester.startGesture(
      const Offset(20, 20),
      kind: PointerDeviceKind.mouse,
    );
    await drag.moveBy(const Offset(40, 30));
    await tester.pump(const Duration(milliseconds: 50));
    await drag.up();
    await tester.pumpAndSettle();
    expect(find.byType(ChatVideoDialog), findsOneWidget);
  });

  testWidgets('expanded, a tap at the edge stays in it', (tester) async {
    await pumpHost(tester);
    await open(tester, 'Video');
    await tester.tap(find.byTooltip('Expand'));
    await tester.pumpAndSettle();

    await tester.tapAt(Offset(20, _room.height - 20));
    await tester.pumpAndSettle();
    expect(find.byType(ChatVideoDialog), findsOneWidget);
  });

  testWidgets('F goes full screen from the smaller window and back', (
    tester,
  ) async {
    await pumpHost(tester);
    await open(tester, 'Video');

    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.pumpAndSettle();
    expect(windowCalls, contains('setFullScreen'));
    expect(window(tester), _room);
    // Full screen has no smaller size to go to.
    expect(find.byTooltip('Expand'), findsNothing);
    expect(find.byTooltip('Restore'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.pumpAndSettle();
    expect(window(tester), small);
    expect(find.byTooltip('Expand'), findsOneWidget);
  });
}

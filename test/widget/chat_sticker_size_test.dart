import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/usecases/is_sticker_attachment.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_shared_attachments_providers.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_image_body.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

// A 1×1 PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

ImageContent _image(String name, {int? width, int? height, int fileId = 7}) =>
    ImageContent(
      fileId: fileId,
      name: name,
      size: 1000,
      time: 0,
      width: width,
      height: height,
    );

ChatMessage _message(ImageContent image, {SendState? state}) => ChatMessage(
  accountId: 'zt',
  gid: 'g1',
  chatGid: 'c1',
  senderId: 1,
  sentAt: DateTime(2026, 12, 2),
  content: image,
  isMine: true,
  sendState: state ?? SendState.sent,
);

/// Stickers all show in the same 128 square, whatever size they were sent
/// at; photos keep their own shape.
void main() {
  Future<void> pump(
    WidgetTester tester,
    ImageContent image, {
    SendState? state,
  }) async {
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          stickerAttachmentTestProvider.overrideWith(
            (ref) async => const IsStickerAttachment(),
          ),
          chatAttachmentProvider.overrideWith((ref, key) async => Ok(_png)),
          chatDownloadProgressProvider.overrideWith(
            (ref, key) => const Stream<double>.empty(),
          ),
          chatPendingUploadBytesProvider('g1').overrideWithValue(_png),
          chatUploadProgressProvider(
            'g1',
          ).overrideWith((ref) => const Stream<double>.empty()),
        ],
        child: MaterialApp(
          theme: buildAppTheme(
            variant: AppThemeVariant.light,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: ChatImageBody(
                accountId: 'zt',
                message: _message(image, state: state),
                image: image,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Image picture(WidgetTester tester) =>
      tester.widget<Image>(find.byType(Image));

  /// The picture's box, its fit, and the width it is decoded at.
  void expectShown(
    WidgetTester tester, {
    required Size size,
    required BoxFit fit,
  }) {
    final box = tester.getSize(find.byType(Image));
    expect(box.width, moreOrLessEquals(size.width, epsilon: 0.5));
    expect(box.height, moreOrLessEquals(size.height, epsilon: 0.5));
    final image = picture(tester);
    expect(image.fit, fit);
    // Decoded at the box's width on this 2× screen, not at the file's.
    expect((image.image as ResizeImage).width, (size.width * 2).round());
  }

  const sticker = Size.square(128);

  for (final (name, w, h) in [
    ('wn-sticker_cat.png', 256, 256), // the older sets
    ('001.webp', 128, 128), // Pepe and Telegram sets
    ('worknexus-focus.png', 200, 133), // not square
  ]) {
    testWidgets('a sticker sent at $w×$h shows at 128×128', (tester) async {
      await pump(tester, _image(name, width: w, height: h));
      expectShown(tester, size: sticker, fit: BoxFit.contain);
    });
  }

  testWidgets('a sticker sent with no size shows at 128×128', (tester) async {
    await pump(tester, _image('wn-sticker_dog.png'));
    expectShown(tester, size: sticker, fit: BoxFit.contain);
  });

  testWidgets('a photo keeps its shape, scaled into 360', (tester) async {
    await pump(tester, _image('IMG_0001.jpg', width: 800, height: 533));
    expectShown(tester, size: const Size(360, 239.85), fit: BoxFit.cover);
  });

  testWidgets('a sticker being sent is the size it will be once sent', (
    tester,
  ) async {
    await pump(
      tester,
      _image('wn-sticker_cat.png', width: 256, height: 256, fileId: 0),
      state: SendState.pending,
    );
    expectShown(tester, size: sticker, fit: BoxFit.contain);
  });
}

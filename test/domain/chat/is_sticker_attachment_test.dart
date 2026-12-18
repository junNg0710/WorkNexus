import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_sticker.dart';
import 'package:work_nexus/features/chat/domain/usecases/is_sticker_attachment.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';
import 'package:work_nexus/features/chat/domain/value_objects/sticker_file_name.dart';

ImageContent _image(String name, [int size = 1200]) =>
    ImageContent(fileId: 7, name: name, size: size, time: 1);

void main() {
  final isSticker = IsStickerAttachment.forLibrary(const [
    ChatSticker(
      id: 'assets/stickers/WorkNexus/ko_can_biet.png',
      pack: 'WorkNexus',
      name: 'ko_can_biet.png',
      location: 'assets/stickers/WorkNexus/ko_can_biet.png',
    ),
    // One of the user's own, named after the photo it came from.
    ChatSticker(
      id: '/stickers/1781680839_IMG_3403.JPG',
      pack: '',
      name: 'IMG_3403.JPG',
      location: '/stickers/1781680839_IMG_3403.JPG',
      custom: true,
    ),
  ]);

  group('StickerFileName', () {
    test('marks a name once, however often it is passed', () {
      expect(StickerFileName.of('001.webp'), 'wn-sticker_001.webp');
      expect(
        StickerFileName.of(StickerFileName.of('001.webp')),
        'wn-sticker_001.webp',
      );
    });

    test('shows a marked name without its mark', () {
      expect(StickerFileName.shown('wn-sticker_cam_on.png'), 'cam_on.png');
      expect(StickerFileName.shown('WN-Sticker_cam_on.png'), 'cam_on.png');
      expect(StickerFileName.shown('screenshot.png'), 'screenshot.png');
    });
  });

  test('an image sent under the sticker mark is a sticker', () {
    expect(isSticker(_image('wn-sticker_my_cat.webp')), isTrue);
    expect(const IsStickerAttachment()(_image('wn-sticker_x.png')), isTrue);
  });

  test("the panic switch's sticker is a sticker", () {
    expect(isSticker(_image('worknexus-thayvo-v1.png', 22350)), isTrue);
    expect(isSticker(_image('worknexus-thayvo-demo-v1.png')), isTrue);
  });

  test('a numbered webp (Pepe or imported sets) is a sticker, any size', () {
    for (final size in [1208, 75486, 239026]) {
      expect(isSticker(_image('009.webp', size)), isTrue);
    }
    // Known without the library too: teammates' sets are not on this one.
    expect(const IsStickerAttachment()(_image('024.webp')), isTrue);
  });

  test('a bundled sticker is known by name, whatever its size', () {
    // The set was redrawn: older sends are larger than today's file.
    expect(isSticker(_image('ko_can_biet.png', 22019)), isTrue);
    expect(isSticker(_image('ko_can_biet.png', 11508)), isTrue);
    expect(const IsStickerAttachment()(_image('ko_can_biet.png')), isFalse);
  });

  test("an own sticker's name is no sign: a photo can share it", () {
    expect(isSticker(_image('IMG_3403.JPG', 64000)), isFalse);
    expect(isSticker(_image('wn-sticker_IMG_3403.JPG')), isTrue);
  });

  test('ordinary images are kept, small or not', () {
    for (final name in [
      'image.png',
      'Screenshot 2026-12-04 at 10.22.56.png',
      'QQ-la-gi-11.webp',
      '01.webp',
      '0001.webp',
      '001.png',
      '',
    ]) {
      expect(isSticker(_image(name, 900)), isFalse, reason: name);
    }
  });

  test('only images are stickers: files keep their place', () {
    expect(
      isSticker(
        const FileContent(
          fileId: 8,
          name: 'wn-sticker_001.webp',
          size: 1200,
          time: 1,
        ),
      ),
      isFalse,
    );
  });
}

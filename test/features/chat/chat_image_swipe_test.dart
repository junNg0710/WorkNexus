import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_image_swipe.dart';

void main() {
  ChatImageSwipe swipe(
    double dx, {
    double velocity = 0,
    bool hasPrevious = true,
    bool hasNext = true,
  }) => decideChatImageSwipe(
    dx: dx,
    velocity: velocity,
    width: 1000,
    hasPrevious: hasPrevious,
    hasNext: hasNext,
  );

  group('decideChatImageSwipe', () {
    test('a drag past a fifth of the width goes on, a shorter one stays', () {
      expect(swipe(-250), ChatImageSwipe.next);
      expect(swipe(250), ChatImageSwipe.previous);
      expect(swipe(-150), ChatImageSwipe.stay);
      expect(swipe(150), ChatImageSwipe.stay);
    });

    test('a quick fling goes on however short', () {
      expect(swipe(-30, velocity: -900), ChatImageSwipe.next);
      expect(swipe(30, velocity: 900), ChatImageSwipe.previous);
    });

    test('flung back against the drag, it stays', () {
      expect(swipe(-400, velocity: 900), ChatImageSwipe.stay);
      expect(swipe(400, velocity: -900), ChatImageSwipe.stay);
    });

    test('a slow release decides by distance', () {
      expect(swipe(-400, velocity: 300), ChatImageSwipe.next);
    });

    test('nothing past the first or the last image', () {
      expect(swipe(-600, hasNext: false), ChatImageSwipe.stay);
      expect(swipe(600, hasPrevious: false), ChatImageSwipe.stay);
      expect(swipe(-10, velocity: -2000, hasNext: false), ChatImageSwipe.stay);
      // The other way is still open.
      expect(swipe(600, hasNext: false), ChatImageSwipe.previous);
    });
  });

  group('chatImageDragOffset', () {
    test('follows the drag where there is an image', () {
      expect(chatImageDragOffset(-300, hasPrevious: true, hasNext: true), -300);
      expect(chatImageDragOffset(300, hasPrevious: true, hasNext: true), 300);
    });

    test('gives a little past the first or the last', () {
      expect(chatImageDragOffset(-300, hasPrevious: true, hasNext: false), -75);
      expect(chatImageDragOffset(300, hasPrevious: false, hasNext: true), 75);
    });
  });
}

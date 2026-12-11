import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/util/image_decode_size.dart';
import 'package:work_nexus/core/widgets/workspace_badge.dart';

void main() {
  test('a cover square decodes wide enough for a 2:1 source', () {
    // 32 pt at 2x is 64 px drawn; a 2:1 source needs 128 px of width for
    // its short side to reach 64 px.
    expect(coverDecodeWidthFor(32, 2), 128);
    expect(coverDecodeWidthFor(16.5, 1.5), 50);
  });

  test('fitDecode bounds both sides, keeps the shape, never upscales', () {
    final provider =
        fitDecode(MemoryImage(Uint8List(1)), const Size(100.2, 50))
            as ResizeImage;
    expect(provider.width, 101);
    expect(provider.height, 50);
    expect(provider.policy, ResizeImagePolicy.fit);
    expect(provider.allowUpscaling, isFalse);
  });

  test('a workspace picture icon gives the same bytes on every build', () {
    const icon =
        'data:image/png;base64,'
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/p9sAAAAASUVORK5CYII=';
    final first = workspaceIconImageBytes(icon);
    expect(first, isNotNull);
    // The image cache keys raw bytes by identity: new bytes each build
    // meant a new cache entry and decode per rebuild.
    expect(identical(workspaceIconImageBytes(icon), first), isTrue);
    expect(workspaceIconImageBytes('briefcase'), isNull);
  });
}

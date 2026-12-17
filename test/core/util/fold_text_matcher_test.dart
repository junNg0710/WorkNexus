import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/util/fold_text.dart';

void main() {
  const fold = FoldText();
  String? found(String query, String text) =>
      fold.matcher(query)?.firstMatch(text)?[0];

  test('finds the words as they are written, whatever case and accents', () {
    expect(found('loi', 'Sửa LỖI rồi'), 'LỖI');
    expect(found('Lỗi', 'sua loi roi'), 'loi');
    expect(found('duong', 'Đường về'), 'Đường');
    expect(found('loi', 'lỗi'), 'lỗi', reason: 'NFD');
    expect(found('bản mới', 'bản\n  mới nhất'), 'bản\n  mới');
    expect(found('ban', 'abc'), isNull);
  });

  test('reads the query as it is typed, not as a pattern', () {
    expect(found('a.b (c)*', 'x A.B (C)* y'), 'A.B (C)*');
    expect(found('a.b', 'axb'), isNull);
    expect(found('[x]', 'x'), isNull);
    expect(found('👍', 'ok 👍 nhé'), '👍');
  });

  test('nothing to look for', () {
    expect(fold.matcher(''), isNull);
    expect(fold.matcher('  \n'), isNull);
  });

  test('agrees with comparing the folded texts', () {
    final random = Random(7);
    const letters = 'aAáẠbdĐđeếiIỉoơỢuưyỹ  \ń.*[_-';
    String some(int length) => [
      for (var i = 0; i < length; i++) letters[random.nextInt(letters.length)],
    ].join();
    for (var i = 0; i < 4000; i++) {
      final text = some(14);
      final query = some(1 + random.nextInt(3));
      final folded = fold(query);
      if (folded.isEmpty) continue;
      expect(
        fold.matcher(query)!.hasMatch(text),
        fold(text).contains(folded),
        reason: '"$query" in "$text"',
      );
    }
  });
}

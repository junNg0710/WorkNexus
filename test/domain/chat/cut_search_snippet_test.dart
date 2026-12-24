import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/domain/usecases/cut_search_snippet.dart';

void main() {
  const cut = CutSearchSnippet();
  String shown(List<SearchSnippetPart> parts) =>
      parts.map((p) => p.hit ? '[${p.text}]' : p.text).join();

  test('marks every match', () {
    expect(
      shown(cut('lỗi này là lỗi cũ', RegExp('lỗi'))),
      '[lỗi] này là [lỗi] cũ',
    );
  });

  test('starts near a match far into the text, at a word', () {
    final text = '${'đầu dòng ' * 20}có lỗi ở đây';
    final parts = cut(text, RegExp('lỗi'));
    expect(parts.first, (text: '…', hit: false));
    expect(shown(parts), endsWith('có [lỗi] ở đây'));
    expect(shown(parts), matches(RegExp('^…(đầu|dòng) ')));
    expect(shown(parts).length, lessThan(60));
  });

  test('leaves out what three lines have no room for', () {
    final parts = cut('lỗi ${'rất dài ' * 60}lỗi', RegExp('lỗi'));
    expect(parts.where((p) => p.hit), hasLength(1));
    expect(parts.last.text, '…');
    expect(shown(parts).length, lessThan(190));
  });

  test('a text without spaces, or with nothing to find, is cut all the '
      'same', () {
    final long = '${'x' * 200}y${'x' * 300}';
    expect(shown(cut(long, RegExp('y'))), contains('[y]'));
    expect(shown(cut(long, null)).length, lessThan(190));
    expect(shown(cut('ngắn', null)), 'ngắn');
    expect(cut('', RegExp('y')), isEmpty);
  });

  test('keeps a match far into a long address', () {
    final text = 'Xem https://host/${'a/' * 150}lỗi/${'b/' * 150} nhé';
    final parts = cut(text, RegExp('lỗi'));
    expect(parts.first.text, '…');
    expect(shown(parts), contains('[lỗi]'));
    expect(shown(parts).length, lessThan(230));
  });

  test('never inside an emoji', () {
    for (var lead = 60; lead < 70; lead++) {
      final parts = cut('${'a' * (lead % 3)}${'👍' * 60}y', RegExp('y'));
      for (final part in parts) {
        final first = part.text.codeUnitAt(0);
        expect(first >= 0xDC00 && first < 0xE000, isFalse);
      }
    }
  });
}

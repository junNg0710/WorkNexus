import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/util/fold_text.dart';
import 'package:work_nexus/core/util/markdown_marks.dart';
import 'package:work_nexus/core/widgets/markdown_text.dart';
import 'package:work_nexus/core/widgets/text_marks.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

void main() {
  const mark = TextStyle(backgroundColor: Color(0xFFFFEE00));
  final marks = TextMarks(words: RegExp('lỗi'), style: mark);

  /// The marked parts of every text on screen, and all of each text.
  (List<String>, List<String>) drawn(WidgetTester tester) {
    final marked = <String>[];
    final all = <String>[];
    for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
      all.add(text.text.toPlainText(includePlaceholders: false));
      text.text.visitChildren((span) {
        if (span is TextSpan &&
            span.text != null &&
            span.style?.backgroundColor == mark.backgroundColor) {
          marked.add(span.text!);
        }
        return true;
      });
    }
    return (marked, all);
  }

  test('marks words that go on from one piece into the next, and keeps what '
      'each piece is', () {
    final tap = TapGestureRecognizer();
    addTearDown(tap.dispose);
    const bold = TextStyle(fontWeight: FontWeight.w600);
    final out = marks.on([
      const TextSpan(text: 'có l'),
      TextSpan(text: 'ỗi rồi', style: bold, recognizer: tap),
    ]);
    expect(out.map((s) => s.text), ['có ', 'l', 'ỗi', ' rồi']);
    expect(out[1].style, mark);
    expect(out[2].style, bold.merge(mark));
    expect(out[2].recognizer, tap);
    expect(out[3].style, bold);
  });

  test('nothing to mark leaves the pieces as they are', () {
    const pieces = [TextSpan(text: 'không có')];
    expect(marks.on(pieces), same(pieces));
  });

  /// What [drawn] gives for [source], and the addresses its links open.
  Future<(List<String>, List<String>, List<String>)> pump(
    WidgetTester tester,
    String source,
    TextMarks? marks,
  ) async {
    final links = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        theme: buildAppTheme(
          variant: AppThemeVariant.light,
          surface: SurfaceStyle.outline,
          density: AppDensity.comfortable,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: MarkdownText(
              source,
              marks: marks,
              isPlainLink: (url) {
                links.add(url);
                return false;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final (marked, all) = drawn(tester);
    return (marked, all, links);
  }

  testWidgets('Markdown marks the words in text, emphasis, lists, tables, '
      'links and code, and draws the same text', (tester) async {
    const source = '''
Một lỗi **rất lỗi** và `mã lỗi` ở [trang lỗi](https://a.vn/x).

- mục lỗi

| Cột |
| --- |
| ô lỗi |

```
code lỗi
```
''';
    final (unmarked, plain, links) = await pump(tester, source, null);
    expect(unmarked, isEmpty);
    final (marked, text, linksNow) = await pump(tester, source, marks);
    expect(text, plain);
    expect(links, ['https://a.vn/x']);
    expect(linksNow, links);
    // The code is drawn by a selectable text, not a RichText.
    expect(marked, List.filled(6, 'lỗi'));
    final code = tester.widget<SelectableText>(find.byType(SelectableText));
    expect(code.textSpan!.children!.map((s) => (s as TextSpan).style).toSet(), {
      null,
      mark,
    });
    expect((await pump(tester, source, null)).$1, isEmpty);
  });

  testWidgets('marks never change what Markdown shows or where its links go, '
      'whatever is looked for', (tester) async {
    final random = Random(11);
    const pieces = [
      '1. một mục',
      '- [ ] việc 1',
      '- [x] việc xong',
      '## Tiêu đề 2',
      '> trích [@An](@#40) lỗi',
      'https://zt.example.com/bug-view-12.html?a=1&b=2',
      '[Bug \\[UI\\] 12](https://zt.example.com/bug-view-12.html)',
      '**đậm 1** _nghiêng_ ~~bỏ~~ `mã 1. -`',
      '***cả hai*** snake_case_1 2*3*4',
      '| a | b |\n| --- | :-: |\n| 1 | **lỗi** |',
      '```dart\nfinal a = 1; // lỗi -\n```',
      'a \\* b \\_ c &amp; d < e > f <b>g</b>',
      'một dòng\nrồi một dòng',
      'giá 5\$ và 10\$, (1) a.b [x]',
      '![ảnh 1](https://a.vn/1.png)',
      '---',
      '1.',
      '-',
      'a'
          'é 👍 lỗi: lỗi',
    ];
    const queries = [
      '1', '2', '-', '.', 'a', 'b', 'lỗi', 'một', 'x', '*', '_', '[', ']', //
      '|',
      '#',
      '(',
      ')',
      'https',
      'bug',
      'zt',
      'view-12',
      'html?a',
      '@#',
      '1.',
      '- ',
      'é',
      '@an',
      'an',
      '40', //
      '<', '>', '&', 'amp', ';', '`', '~', '!', ':', '/', '=', r'\\', r'\$', //
      'dart', 'snake_case', 'case_1', 'a 1', 'đậm 1', '👍', '[x]', 'm',
    ];
    const fold = FoldText();
    for (var i = 0; i < 260; i++) {
      final source = [
        for (var n = 1 + random.nextInt(4); n > 0; n--)
          pieces[random.nextInt(pieces.length)],
      ].join(random.nextBool() ? '\n\n' : '\n');
      final words = fold.matcher(queries[i % queries.length]);
      if (words == null) continue;
      final (_, plain, links) = await pump(tester, source, null);
      final (_, text, linksNow) = await pump(
        tester,
        source,
        TextMarks(words: words, style: mark),
      );
      expect(
        text,
        plain,
        reason: '"${queries[i % queries.length]}" in\n$source',
      );
      expect(linksNow, links, reason: source);
      expect(tester.takeException(), isNull);
    }
  });

  test('a long message full of what never closes is marked in no time', () {
    final words = const FoldText().matcher('a')!;
    for (final piece in [
      '<a ',
      r'\( a ',
      r'\[ a ',
      '[a [b ',
      '[a](',
      '`` a ` ',
      '~~~a\n',
    ]) {
      final source = piece * (15000 ~/ piece.length);
      final watch = Stopwatch()..start();
      wrapMarkdownWords(source, words);
      // Well under a tenth of this; what is never given up on took longer.
      expect(watch.elapsedMilliseconds, lessThan(1500), reason: piece);
    }
  });
}

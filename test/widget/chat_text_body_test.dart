import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_group_scope.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_body.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

const _zentao = 'https://zt.example.com/zentao';
const _gitlab = 'https://git.example.com/app/mobile_app/-';

Future<void> _pump(
  WidgetTester tester,
  String text, {
  bool markdown = false,
  double width = 600,
  bool group = false,
}) => tester.pumpWidget(
  ProviderScope(
    child: MaterialApp(
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      theme: buildAppTheme(
        variant: AppThemeVariant.light,
        surface: SurfaceStyle.outline,
        density: AppDensity.comfortable,
      ),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: ChatGroupScope(
              group: group,
              child: ChatTextBody(
                accountId: 'a',
                text: text,
                markdown: markdown,
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

/// Everything written on screen, the pieces in order.
String _shown(WidgetTester tester) => tester
    .widgetList<RichText>(find.byType(RichText))
    .map((t) => t.text.toPlainText(includePlaceholders: false))
    .join('|');

/// The underlined pieces of [text].
Iterable<String> _links(RichText text) {
  final found = <String>[];
  text.text.visitChildren((span) {
    if (span is TextSpan &&
        span.text != null &&
        span.style?.decoration == TextDecoration.underline) {
      found.add(span.text!);
    }
    return true;
  });
  return found;
}

void main() {
  for (final markdown in [false, true]) {
    final kind = markdown ? 'formatted' : 'plain';

    testWidgets('$kind: every link is shown as it was sent', (tester) async {
      const urls = [
        '$_zentao/bug-view-18432.html',
        '$_zentao/task-view-7.html',
        '$_zentao/story-view-9.html',
        '$_gitlab/merge_requests/642',
        '$_gitlab/issues/3',
        'https://example.com/a_b',
      ];
      await _pump(tester, urls.join(' and '), markdown: markdown);
      final links = tester
          .widgetList<RichText>(find.byType(RichText))
          .expand(_links);
      for (final url in urls) {
        expect(links, contains(url));
      }
      expect(_shown(tester), isNot(contains('#18432')));
    });
  }

  testWidgets('a link with words of its own keeps them', (tester) async {
    await _pump(
      tester,
      '**Note** [the crash]($_zentao/bug-view-1.html)',
      markdown: true,
    );
    expect(_shown(tester), contains('the crash'));
    expect(_shown(tester), isNot(contains('Bug')));
  });

  /// The style of the piece of the shown text that reads [text].
  TextStyle? styleOf(WidgetTester tester, String text) {
    TextStyle? found;
    for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
      rich.text.visitChildren((span) {
        if (span is TextSpan && span.text == text) {
          found = span.style;
          return false;
        }
        return true;
      });
    }
    return found;
  }

  for (final markdown in [false, true]) {
    final kind = markdown ? 'formatted' : 'plain';

    testWidgets('$kind: @all in a group is drawn like a mention', (
      tester,
    ) async {
      await _pump(
        tester,
        '[@Minh](@#4) và @all xem, gửi team@all.vn',
        markdown: markdown,
        group: true,
      );
      final all = styleOf(tester, '@all');
      expect(all?.fontWeight, FontWeight.w600);
      expect(all?.color, isNotNull);
      expect(all?.color, styleOf(tester, '@Minh')?.color);
      expect(all?.decoration, isNot(TextDecoration.underline));
      expect(_shown(tester), contains('team@all.vn'));
      expect(
        styleOf(tester, 'team@all.vn')?.fontWeight,
        isNot(FontWeight.w600),
      );
    });

    testWidgets('$kind: @all outside a group is plain text', (tester) async {
      await _pump(tester, 'Nhờ @all xem', markdown: markdown);
      expect(_shown(tester), contains('@all'));
      expect(styleOf(tester, '@all')?.fontWeight, isNot(FontWeight.w600));
    });
  }

  testWidgets('formatted: @all in code is left as code', (tester) async {
    await _pump(tester, 'gõ `@all` **để** gọi', markdown: true, group: true);
    expect(styleOf(tester, '@all')?.fontWeight, isNot(FontWeight.w600));
  });
}

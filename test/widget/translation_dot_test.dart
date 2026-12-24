import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/value_objects/translation_state.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/widgets/badges.dart';

void main() {
  Future<Size> dotSize(WidgetTester tester, TranslationState state) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(
          variant: AppThemeVariant.light,
          surface: SurfaceStyle.outline,
          density: AppDensity.comfortable,
        ),
        home: Center(child: TranslationDot(state)),
      ),
    );
    return tester.getSize(find.byType(TranslationDot));
  }

  testWidgets('a ticket without a translation shows no dot', (tester) async {
    expect(await dotSize(tester, TranslationState.none), Size.zero);
    for (final state in TranslationState.values) {
      if (state == TranslationState.none) continue;
      expect((await dotSize(tester, state)).width, 7, reason: state.name);
    }
  });
}

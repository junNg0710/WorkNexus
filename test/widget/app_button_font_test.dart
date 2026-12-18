import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/widgets/app_button.dart';

void main() {
  for (final font in ['Be Vietnam Pro', 'Poppins']) {
    testWidgets('a button label is set in the app font ($font)', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(
            variant: AppThemeVariant.light,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
            fontFamily: font,
          ),
          home: Scaffold(
            body: AppButton.filled(onPressed: () {}, child: const Text('Save')),
          ),
        ),
      );

      final label = tester.widget<RichText>(
        find.descendant(
          of: find.byType(AppButton),
          matching: find.byType(RichText),
        ),
      );
      expect(label.text.style?.fontFamily, font);
      expect(label.text.style?.fontFamilyFallback, contains('Be Vietnam Pro'));
    });
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/theme/fonts.dart';
import 'package:work_nexus/core/widgets/app_button.dart';

void main() {
  // A button's Material replaces the ambient text style, so a label without
  // a family fell back to the platform's font instead of the app's.
  testWidgets('an AppButton label uses the theme font family', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(
          variant: AppThemeVariant.dark,
          surface: SurfaceStyle.outline,
          density: AppDensity.comfortable,
        ),
        home: Scaffold(
          body: Center(
            child: AppButton.filled(
              onPressed: () {},
              child: const Text('New task'),
            ),
          ),
        ),
      ),
    );

    final label = tester.renderObject<RenderParagraph>(find.text('New task'));
    expect(label.text.style?.fontFamily, kVietnamFont);
  });
}

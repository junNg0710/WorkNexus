import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/widgets/badges.dart';
import 'package:work_nexus/l10n/app_localizations.dart';
import 'package:work_nexus/shared/board/domain/entities/paged_view_state.dart';
import 'package:work_nexus/shared/board/presentation/widgets/paged_column_footer.dart';

/// A column's end while its view's first page loads: skeletons only when
/// the board has nothing from the database to show meanwhile.
void main() {
  Future<int> loads(
    WidgetTester tester, {
    required bool quiet,
    required PagedViewState stream,
  }) async {
    var asked = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(
          variant: AppThemeVariant.dark,
          surface: SurfaceStyle.outline,
          density: AppDensity.comfortable,
        ),
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: Scaffold(
          body: PagedColumnFooter(
            stream: stream,
            visible: 2,
            filtered: false,
            errorText: 'failed',
            onLoadMore: () => asked++,
            onRetry: () {},
            quietFirstPage: quiet,
          ),
        ),
      ),
    );
    await tester.pump();
    return asked;
  }

  testWidgets('with cards from the database, the first page loads unseen', (
    tester,
  ) async {
    final asked = await loads(
      tester,
      quiet: true,
      stream: const PagedViewState(),
    );
    expect(asked, 1);
    expect(find.byType(SkeletonBox), findsNothing);
  });

  testWidgets('with nothing to show yet, the skeletons stand in', (
    tester,
  ) async {
    await loads(tester, quiet: false, stream: const PagedViewState());
    expect(find.byType(SkeletonBox), findsWidgets);
  });

  testWidgets('a later page still shows skeletons as it loads', (tester) async {
    await loads(
      tester,
      quiet: true,
      stream: const PagedViewState(page: 1, total: 120),
    );
    expect(find.byType(SkeletonBox), findsWidgets);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/value_objects/zentao_bug_column.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/settings/app_settings.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/l10n/app_localizations.dart';
import 'package:work_nexus/shared/board/domain/entities/paged_view_state.dart';
import 'package:work_nexus/shared/board/presentation/providers/board_providers.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/build_zentao_bug_board.dart';
import 'package:work_nexus/tools/zentao/presentation/providers/zentao_bug_streams.dart';
import 'package:work_nexus/tools/zentao/presentation/widgets/zentao_bug_column_card.dart';

/// A column's end: its "+" says only what the server said, and a failed
/// page always offers its retry — also a refresh that failed on a view that
/// had every page.
void main() {
  Future<void> pump(WidgetTester tester, PagedViewState view) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialAppSettingsProvider.overrideWithValue(const AppSettings()),
          scopedTicketsOverrideProvider.overrideWith(_Scoped.new),
          zentaoBugColumnStreamProvider(
            ZenTaoBugColumn.resolvedVerify,
          ).overrideWithValue(view),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          theme: buildAppTheme(
            variant: AppThemeVariant.light,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          home: Scaffold(
            body: SizedBox(
              height: 600,
              child: ZenTaoBugColumnCard(
                column: const ZenTaoBugBoardColumn(
                  column: ZenTaoBugColumn.resolvedVerify,
                  tickets: [],
                ),
                width: 280,
                folded: false,
                onFold: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('a failed refresh of a whole view still offers Retry', (
    tester,
  ) async {
    await pump(
      tester,
      const PagedViewState(
        page: 1,
        hasMore: false,
        failure: NetworkFailure('offline'),
      ),
    );
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('0+'), findsNothing);
  });

  testWidgets('a whole view has no "+" and no footer', (tester) async {
    await pump(tester, const PagedViewState(page: 1, hasMore: false));
    expect(find.text('Retry'), findsNothing);
    expect(find.text('0'), findsOneWidget);
  });
}

class _Scoped extends ScopedTicketsOverrideController {
  @override
  List<Never> build() => const [];
}

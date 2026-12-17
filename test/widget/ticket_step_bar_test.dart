import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/chat/domain/value_objects/ticket_flow.dart';
import 'package:work_nexus/features/chat/presentation/widgets/ticket_step_bar.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

void main() {
  Future<void> pump(WidgetTester tester, double width) => tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      theme: buildAppTheme(
        variant: AppThemeVariant.light,
        surface: SurfaceStyle.outline,
        density: AppDensity.comfortable,
      ),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: const TicketStepBar(
              flow: (
                steps: [
                  TicketStep.notConfirmed,
                  TicketStep.confirmed,
                  TicketStep.resolved,
                  TicketStep.closed,
                ],
                current: 3,
                tone: TicketTone.settled,
                open: false,
              ),
              stage: 'Closed',
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('names every stage where there is room', (tester) async {
    await pump(tester, 300);
    expect(find.text('Not confirmed'), findsOneWidget);
    expect(find.text('Closed'), findsOneWidget);
  });

  testWidgets('names the current one alone in a narrow card, inside it', (
    tester,
  ) async {
    await pump(tester, 200);
    expect(find.text('Not confirmed'), findsNothing);
    final bar = tester.getRect(find.byType(TicketStepBar));
    final name = tester.getRect(find.text('Closed'));
    expect(name.right, lessThanOrEqualTo(bar.right));
    expect(name.left, greaterThan(bar.center.dx));
  });
}

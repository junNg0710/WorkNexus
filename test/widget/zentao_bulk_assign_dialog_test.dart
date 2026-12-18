import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart'
    show FlutterQuillLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/di/providers.dart';
import 'package:work_nexus/core/domain/adapters/provider_adapter.dart';
import 'package:work_nexus/core/domain/adapters/ticket_detail_service.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/l10n/app_localizations.dart';
import 'package:work_nexus/shared/detail/presentation/widgets/action_dialog_scaffold.dart';
import 'package:work_nexus/tools/zentao/presentation/detail/zentao_bulk_assign_dialog.dart';
import 'package:work_nexus/tools/zentao/presentation/providers/zentao_selection_providers.dart';

class _MockService extends Mock implements TicketDetailService {}

Ticket _bug(String key, String status) => Ticket(
  id: 'zt:bug:$key',
  accountId: 'zt',
  projectId: 'zt:P',
  providerType: ProviderType.zentao,
  externalKey: key,
  externalType: 'bug',
  title: 'Bug $key',
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.todo,
  providerStatus: status,
  sourceHash: key,
);

void main() {
  final tickets = [
    _bug('1', 'active'),
    _bug('2', 'active'),
    _bug('3', 'closed'),
  ];
  late _MockService service;

  setUpAll(() => registerFallbackValue(tickets.first));

  setUp(() {
    service = _MockService();
    when(
      () => service.assignTicket(
        any(),
        assignee: any(named: 'assignee'),
        comment: any(named: 'comment'),
        left: any(named: 'left'),
      ),
    ).thenAnswer(
      (inv) async =>
          (inv.positionalArguments.first as Ticket).externalKey == '2'
          ? const Err(NetworkFailure('timed out'))
          : const Ok(null),
    );
  });

  testWidgets('assigns what it can and keeps the failed ones ticked', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ticketDetailServiceProvider.overrideWithValue(service),
          providerUsersProvider.overrideWith(
            (ref, id) async => const [
              ProviderUser(account: 'son', displayName: 'Son Vu'),
            ],
          ),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: buildAppTheme(
            variant: AppThemeVariant.light,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          localizationsDelegates: const [
            ...AppL10n.localizationsDelegates,
            FlutterQuillLocalizations.delegate,
          ],
          supportedLocales: AppL10n.supportedLocales,
          home: Scaffold(
            body: Consumer(
              // Stands in for the list, which keeps the selection alive.
              builder: (context, ref, _) => Column(
                children: [
                  Text('ticked ${ref.watch(zentaoSelectionProvider(true))}'),
                  TextButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) =>
                          ZenTaoBulkAssignDialog(tickets: tickets, bugs: true),
                    ),
                    child: const Text('open'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Consumer)),
    );
    container
        .read(zentaoSelectionProvider(true).notifier)
        .set(tickets.map((t) => t.id));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Assign 2 tickets'), findsOneWidget);
    expect(
      find.textContaining('1 ticket is skipped: it is closed'),
      findsOneWidget,
    );

    await tester.tap(find.text('Select a user'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Son Vu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Assign'));
    await tester.pumpAndSettle();

    expect(find.byType(ZenTaoBulkAssignDialog), findsNothing);
    expect(container.read(zentaoSelectionProvider(true)), {'zt:bug:2'});
    expect(
      find.text("Assigned 1 ticket to son · 1 couldn't be assigned: #2"),
      findsOneWidget,
    );
    verify(
      () => service.assignTicket(
        any(),
        assignee: 'son',
        comment: any(named: 'comment'),
      ),
    ).called(2);
  });
}

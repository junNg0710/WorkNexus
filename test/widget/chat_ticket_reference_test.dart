import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/di/providers.dart';
import 'package:work_nexus/core/domain/adapters/zentao_ticket_service.dart';
import 'package:work_nexus/core/domain/entities/account.dart';
import 'package:work_nexus/core/domain/entities/project.dart';
import 'package:work_nexus/core/domain/entities/workspace.dart';
import 'package:work_nexus/core/domain/usecases/resolve_zentao_ticket.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/navigation/navigation_providers.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_body.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

class _MockService extends Mock implements ZenTaoTicketService {}

void main() {
  late _MockService service;

  setUp(() => service = _MockService());

  Future<void> pump(
    WidgetTester tester,
    String text, {
    bool markdown = false,
    bool synced = true,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          resolveZenTaoTicketProvider.overrideWithValue(
            ResolveZenTaoTicket(service, isSynced: (_) => synced),
          ),
          lookupsProvider.overrideWith(
            (ref) => (
              accounts: const {
                'zt': Account(
                  id: 'zt',
                  workspaceId: 'ws',
                  providerType: ProviderType.zentao,
                  handle: 'me',
                  baseUrl: 'https://zt.example.com/zentao',
                ),
              },
              workspaces: const <String, Workspace>{},
              projects: const <String, Project>{},
            ),
          ),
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
            body: ChatTextBody(accountId: 'zt', text: text, markdown: markdown),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  String? openTicket(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(find.byType(ChatTextBody)),
  ).read(openTicketIdProvider);

  testWidgets('a bug named in plain text opens from the chat', (tester) async {
    await pump(tester, 'Bug 1092 đã sửa xong');
    await tester.tapOnText(find.textRange.ofSubstring('Bug 1092'));
    await tester.pumpAndSettle();
    expect(openTicket(tester), 'zt:bug:1092');
  });

  testWidgets('and in a Markdown message', (tester) async {
    await pump(tester, '**Xong** task #11548', markdown: true);
    await tester.tapOnText(find.textRange.ofSubstring('task #11548'));
    await tester.pumpAndSettle();
    expect(openTicket(tester), 'zt:task:11548');
  });

  testWidgets('a ticket not synced is fetched from the chat\'s server; one '
      'that does not exist says so', (tester) async {
    when(
      () => service.fetchZenTaoTicket(
        host: 'zt.example.com',
        type: 'bug',
        id: '9999',
      ),
    ).thenAnswer((_) async => const Err(NotFoundFailure('no such bug')));
    await pump(tester, 'bug 9999', synced: false);
    await tester.tapOnText(find.textRange.ofSubstring('bug 9999'));
    await tester.pumpAndSettle();
    expect(openTicket(tester), isNull);
    expect(find.textContaining('no such bug'), findsOneWidget);
  });
}

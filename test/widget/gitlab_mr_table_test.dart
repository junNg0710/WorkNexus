import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/l10n/app_localizations.dart';
import 'package:work_nexus/tools/gitlab/presentation/widgets/gitlab_mr_table.dart';

const _mr = Ticket(
  id: 'gl:mr:1',
  accountId: 'gl',
  projectId: 'p',
  providerType: ProviderType.gitlab,
  externalKey: '1',
  externalType: 'MergeRequest',
  title: 'Fix share',
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.review,
  providerStatus: 'opened',
  sourceHash: 'h',
);

void main() {
  Future<void> pump(WidgetTester tester, List<Ticket> tickets) =>
      tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            locale: const Locale('vi'),
            localizationsDelegates: AppL10n.localizationsDelegates,
            supportedLocales: AppL10n.supportedLocales,
            theme: buildAppTheme(
              variant: AppThemeVariant.light,
              surface: SurfaceStyle.outline,
              density: AppDensity.comfortable,
            ),
            home: Scaffold(body: GitLabMrTable(tickets: tickets)),
          ),
        ),
      );

  testWidgets("the MR table is headed in the app's language", (tester) async {
    await pump(tester, const [_mr]);
    for (final heading in ['Tiêu đề', 'Trạng thái', 'Cập nhật']) {
      expect(find.text(heading), findsOneWidget);
    }
  });

  testWidgets("an empty MR table says so in the app's language", (
    tester,
  ) async {
    await pump(tester, const []);
    expect(find.text('Không có merge request nào ở đây'), findsOneWidget);
  });
}

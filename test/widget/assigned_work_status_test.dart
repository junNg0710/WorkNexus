import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/workspace_overview/domain/entities/assigned_work_item.dart';
import 'package:work_nexus/features/workspace_overview/presentation/util/my_work_status.dart';
import 'package:work_nexus/features/workspace_overview/presentation/widgets/my_work_meta.dart';
import 'package:work_nexus/features/workspace_overview/presentation/widgets/my_work_row.dart';
import 'package:work_nexus/l10n/app_localizations.dart';
import 'package:work_nexus/l10n/app_localizations_vi.dart';

AssignedWorkItem _item(
  ProviderType provider,
  String type,
  String raw, [
  UnifiedStatus status = UnifiedStatus.todo,
]) => AssignedWorkItem(
  ticketId: 't',
  provider: provider,
  externalType: type,
  displayKey: '1',
  title: 't',
  status: status,
  statusLabel: raw,
  reason: AssignedReason.assignee,
);

void main() {
  test("assigned work names its status in the app's language", () {
    final l = AppL10nVi();
    String label(AssignedWorkItem item) => assignedWorkStatusLabel(l, item);

    expect(label(_item(ProviderType.zentao, 'Bug', 'active')), 'Cần sửa');
    expect(label(_item(ProviderType.zentao, 'Task', 'wait')), 'Chưa bắt đầu');
    expect(
      label(
        _item(ProviderType.zentao, 'Task', 'doing', UnifiedStatus.inprogress),
      ),
      'Đang làm',
    );
    expect(
      label(_item(ProviderType.gitlab, 'MergeRequest', 'opened')),
      'Đang mở',
    );
    expect(label(_item(ProviderType.github, 'Issue', 'open')), 'Đang mở');
    expect(
      label(_item(ProviderType.github, 'PullRequest', 'draft')),
      'Bản nháp',
    );
    expect(
      label(_item(ProviderType.zentao, 'Story', 'changing')),
      'changing',
      reason: 'a code without a word of its own shows as it is',
    );
  });

  testWidgets('a task on the Overview shows its deadline', (tester) async {
    Future<void> pump(String? deadline) => tester.pumpWidget(
      ProviderScope(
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
            body: MyWorkRow(
              ticket: Ticket(
                id: 'zt:task:1',
                accountId: 'zt',
                projectId: 'p',
                providerType: ProviderType.zentao,
                externalKey: '1',
                externalType: 'Task',
                title: 'Share button',
                body: '',
                priority: Priority.medium,
                status: UnifiedStatus.todo,
                providerStatus: 'wait',
                sourceHash: 'h',
                providerEntity: ZenTaoTaskEntity(deadline: deadline),
              ),
            ),
          ),
        ),
      ),
    );

    await pump('2026-10-12');
    expect(find.byType(MyWorkDueFact), findsOneWidget);
    expect(find.text('Due Oct 12'), findsOneWidget);

    await pump(null);
    expect(find.byType(MyWorkDueFact), findsNothing);
  });
}

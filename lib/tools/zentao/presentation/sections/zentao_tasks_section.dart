import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/domain/entities/account.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/tools/tool_module.dart';
import '../../../../core/widgets/app_state_view.dart';
import '../../../../l10n/app_localizations.dart';
import '../list/zentao_list_view.dart';
import '../util/keep_task_board_scope.dart';
import '../util/zentao_quick_scope.dart';
import '../widgets/zentao_board_lanes.dart';
import '../widgets/zentao_board_toolbar.dart';
import '../widgets/zentao_task_board_view.dart';
import '../widgets/zentao_task_section_header.dart';

/// The L5 Viewport section for ZenTao Tasks, formatted after slide 02 (specs.md §5.1, §5.2).
/// Displays Viewport Header (Scope dot, name, count, + New task), View Mode Tabs,
/// Quick Filter Chips (All, Assigned to me, Due this week), and Dropdown Filter Chips.
class ZentaoTasksSection extends ConsumerWidget {
  const ZentaoTasksSection({
    super.key,
    required this.account,
    required this.location,
  });

  final Account account;
  final ToolLocation location;

  /// The bug board's modes, in its order, so both boards read alike.
  static List<ToolViewMode> get modes => [
    ToolViewMode(
      id: const ViewModeId('board'),
      label: (l) => l.viewBoard,
      icon: LucideIcons.kanban300,
    ),
    ToolViewMode(
      id: const ViewModeId('list'),
      label: (l) => l.viewList,
      icon: LucideIcons.list300,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final viewMode =
        location.viewModes[location.section] ??
        ref.watch(rememberedViewModeProvider(location.section)) ??
        const ViewModeId('board');
    keepTaskBoardScope(context, ref, account, location);

    final list = viewMode.value == 'list';
    // Until an execution is picked (or none could be): tasks are listed per
    // execution only.
    final picked = taskBoardHasExecution(ref, account, location);
    // The board keeps its rare columns' first looks only once it shows its
    // own execution's tasks as the database holds them.
    final ZenTaoBoardLook look = (
      scope: location.scopeId,
      ready:
          picked &&
          TickerMode.valuesOf(context).enabled &&
          ref.watch(ticketsProvider.select((t) => t.hasValue)),
    );

    final scope = watchZenTaoQuickScope(ref, bugs: false);

    // One page fill under the header, the toolbar and the board.
    // The page's width decides which of the list's columns show.
    return ColoredBox(
      color: context.chatColors.canvas,
      child: LayoutBuilder(
        builder: (context, box) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ZentaoTaskSectionHeader(account: account, location: location),
            ZenTaoBoardToolbar(
              bugs: false,
              modes: modes,
              viewMode: viewMode,
              room: box.maxWidth,
              filtering: scope != ZenTaoQuickScope.related,
              scopes: zenTaoQuickScopeTabs(context, ref, scope, bugs: false),
            ),
            Expanded(
              child: switch ((picked, list)) {
                (false, _) => AppStateView.empty(
                  icon: LucideIcons.listChecks300,
                  title: l.zentaoPickExecution,
                ),
                (true, true) => ZenTaoListView(bugs: false, room: box.maxWidth),
                (true, false) => ZenTaoTaskBoardView(look: look),
              },
            ),
          ],
        ),
      ),
    );
  }
}

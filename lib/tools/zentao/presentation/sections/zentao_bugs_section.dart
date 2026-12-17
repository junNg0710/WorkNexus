import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/domain/entities/account.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/tools/tool_module.dart';
import '../../domain/value_objects/zentao_bug_browse_type.dart';
import '../list/zentao_list_view.dart';
import '../providers/zentao_board_providers.dart';
import '../util/keep_bug_board_product.dart';
import '../util/zentao_quick_scope.dart';
import '../widgets/zentao_board_lanes.dart';
import '../widgets/zentao_board_toolbar.dart';
import '../widgets/zentao_bug_board_view.dart';
import '../widgets/zentao_bug_section_header.dart';

/// The L5 Viewport section for ZenTao Bugs, formatted after slide 02 (specs.md §5.1, §5.2).
/// Displays Viewport Header (Scope dot, name, count, + New bug), View Mode Tabs,
/// Quick Filter Chips (All, Assigned to me), and Filter Button.
class ZentaoBugsSection extends ConsumerWidget {
  const ZentaoBugsSection({
    super.key,
    required this.account,
    required this.location,
  });

  final Account account;
  final ToolLocation location;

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
    final viewMode =
        location.viewModes[location.section] ??
        ref.watch(rememberedViewModeProvider(location.section)) ??
        const ViewModeId('board');

    final scope = watchZenTaoQuickScope(ref, bugs: true);
    final isRelated = scope == ZenTaoQuickScope.related;
    // The chip lives in the per-board filter (a first visit defaults to
    // "related to me"); the bug views that load follow it, or it would be
    // shown over the unclosed views' first pages only.
    final tab = ref.watch(zentaoBugTabProvider);
    final wantTab = isRelated
        ? ZenTaoBugBrowseType.relatedToMe
        : (tab == ZenTaoBugBrowseType.relatedToMe
              ? ZenTaoBugBrowseType.unclosed
              : tab);
    // Only while on screen: the viewport keeps a few sections alive, and an
    // off-screen one must not restart the views another board is loading.
    if (wantTab != tab && TickerMode.valuesOf(context).enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          ref.read(zentaoBugTabProvider.notifier).set(wantTab);
        }
      });
    }

    keepBugBoardProduct(context, ref, account, location);

    final list = viewMode.value == 'list';
    final product = ref.watch(selectedZenTaoProductProvider);
    // The board keeps its rare columns' first looks only once it shows its
    // own product's bugs as the database holds them.
    final ZenTaoBoardLook look = (
      scope: location.scopeId,
      ready:
          TickerMode.valuesOf(context).enabled &&
          product?.accountId == account.id &&
          product?.productId == location.scopeId &&
          ref.watch(ticketsProvider.select((t) => t.hasValue)),
    );

    // One page fill under the header, the toolbar and the board; the page's
    // width decides which of the list's columns show.
    return ColoredBox(
      color: context.chatColors.canvas,
      child: LayoutBuilder(
        builder: (context, box) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ZentaoBugSectionHeader(account: account, location: location),
            ZenTaoBoardToolbar(
              bugs: true,
              modes: modes,
              viewMode: viewMode,
              room: box.maxWidth,
              // Related to me is a filter of its own: no Filters there, only
              // the module picked in the side panel.
              filtering: !isRelated,
              scopes: zenTaoQuickScopeTabs(context, ref, scope, bugs: true),
            ),
            Expanded(
              child: list
                  ? ZenTaoListView(bugs: true, room: box.maxWidth)
                  : ZenTaoBugBoardView(look: look),
            ),
          ],
        ),
      ),
    );
  }
}

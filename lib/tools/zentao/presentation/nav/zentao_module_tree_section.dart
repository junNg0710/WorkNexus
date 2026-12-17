import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/board/presentation/providers/board_providers.dart';
import '../../../../shared/shell_pane/sidebar_tree_rows.dart';
import '../../domain/usecases/build_zentao_module_tree.dart';
import '../providers/zentao_module_tree_provider.dart';
import 'zentao_pane_rows.dart';

/// The board's module tree in its side panel: "All modules", then the
/// product's (bugs) or execution's (tasks) modules; a pick shows only that
/// module's tickets.
class ZenTaoModuleTreeSection extends ConsumerWidget {
  const ZenTaoModuleTreeSection({super.key, required this.bugs});

  /// The bug board, else the task board.
  final bool bugs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final picked = ref.watch(filterStateProvider.select((f) => f.modules));
    final filters = ref.read(filterStateProvider.notifier);
    final tree = ref.watch(zentaoModuleTreeProvider(bugs));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ZenTaoPaneHeading(l.zentaoModulesGroup),
        switch (tree) {
          AsyncData(:final value) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ZenTaoPaneRow(
                label: l.zentaoAllModules,
                count: value.total,
                selected: picked.isEmpty,
                onTap: () => filters.selectModule(null),
              ),
              for (final node in value.nodes)
                _ModuleRow(
                  node: node,
                  // A pick of several (from the Filters popover) marks each.
                  selected: picked.contains(node.id),
                  onTap: () => filters.selectModule(node.id),
                ),
              if (value.nodes.isEmpty) _Note(l.zentaoNoModules),
              const _HideEmptyModulesToggle(),
            ],
          ),
          AsyncError() => _Note(l.zentaoModulesUnavailable),
          _ => SidebarStatusRow(label: l.zentaoModulesGroup, loading: true),
        },
      ],
    );
  }
}

class _ModuleRow extends StatelessWidget {
  const _ModuleRow({
    required this.node,
    required this.selected,
    required this.onTap,
  });

  final ZenTaoModuleNode node;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ZenTaoPaneRow(
    label: node.name,
    depth: node.depth,
    count: node.count,
    selected: selected,
    // Empty modules read quieter, as ZenTao's own tree greys them.
    quiet: node.count == 0,
    onTap: onTap,
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.all(context.spacing.sm),
    child: Text(
      text,
      style: context.typography.captionSm.copyWith(
        color: context.colors.textTertiary,
      ),
    ),
  );
}

/// The module list's last row: show or hide the modules with nothing in
/// them.
class _HideEmptyModulesToggle extends ConsumerWidget {
  const _HideEmptyModulesToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final hidden = ref.watch(zentaoHideEmptyModulesProvider);
    return ZenTaoPaneRow(
      label: hidden ? l.zentaoShowEmptyModules : l.zentaoHideEmptyModules,
      onTap: () => ref.read(zentaoHideEmptyModulesProvider.notifier).toggle(),
    );
  }
}

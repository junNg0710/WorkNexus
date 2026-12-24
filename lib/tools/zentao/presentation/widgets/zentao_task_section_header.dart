import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/account.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/navigation/ticket_editor_route.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/zentao_scope_title_provider.dart';
import 'zentao_execution_popover.dart';
import 'zentao_new_ticket_button.dart';
import 'zentao_page_counts.dart';
import 'zentao_pane_toggle.dart';

/// Top Viewport Header for ZenTao Tasks (specs.md §5.1):
/// Interactive scope dropdown selector `[■] {scopeTitle} ▾`, caption (Tasks · [count]),
/// and primary + New task button.
class ZentaoTaskSectionHeader extends ConsumerStatefulWidget {
  const ZentaoTaskSectionHeader({
    super.key,
    required this.account,
    required this.location,
  });

  final Account account;
  final ToolLocation location;

  @override
  ConsumerState<ZentaoTaskSectionHeader> createState() =>
      _ZentaoTaskSectionHeaderState();
}

class _ZentaoTaskSectionHeaderState
    extends ConsumerState<ZentaoTaskSectionHeader> {
  final MenuController _menuController = MenuController();

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final c = context.colors;
    final s = context.spacing;

    final scopeTitle = ref.watch(
      zentaoScopeTitleProvider((
        accountId: widget.account.id,
        scopeId: widget.location.scopeId,
        bugs: false,
      )),
    );
    // Only until the section has picked an execution.
    final displayTitle = scopeTitle ?? l.zentaoProjectsGroup;

    return SizedBox(
      height: context.sizes.pageHeader,
      child: Padding(
        padding: EdgeInsets.fromLTRB(s.xl, 0, s.xl3, 0),
        child: Row(
          spacing: s.md,
          children: [
            ZenTaoPaneToggle(
              accountId: widget.account.id,
              section: widget.location.section,
            ),
            MenuAnchor(
              controller: _menuController,
              alignmentOffset: const Offset(0, 6),
              menuChildren: [
                ZenTaoExecutionPopover(
                  account: widget.account,
                  onClose: _menuController.close,
                ),
              ],
              builder: (context, controller, child) {
                return InkWell(
                  mouseCursor: WidgetStateMouseCursor.clickable,
                  onTap: () {
                    if (controller.isOpen) {
                      controller.close();
                    } else {
                      controller.open();
                    }
                  },
                  borderRadius: BorderRadius.circular(context.radii.sm),
                  hoverColor: c.surfaceSubtle,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: s.xs,
                      vertical: s.xxs,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: Text(
                            displayTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.typography.pageTitle.copyWith(
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                        SizedBox(width: s.xs),
                        Icon(
                          controller.isOpen
                              ? LucideIcons.chevronUp300
                              : LucideIcons.chevronDown300,
                          size: context.sizes.iconMd,
                          color: c.textSecondary,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const ZenTaoPageCountsLine(bugs: false),
            const Spacer(),
            ZenTaoNewTicketButton(
              label: l.newTask,
              onPressed: () => ref
                  .read(appNavProvider.notifier)
                  .openEditor(
                    NewTaskRoute(
                      accountId: widget.account.id,
                      // Filed into the open execution, not ZenTao's current one.
                      // A title means the open execution is the picked one.
                      executionId: scopeTitle == null
                          ? '0'
                          : widget.location.scopeId ?? '0',
                    ),
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

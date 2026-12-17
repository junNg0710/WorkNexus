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
import '../providers/zentao_board_providers.dart';
import '../providers/zentao_scope_title_provider.dart';
import 'zentao_new_ticket_button.dart';
import 'zentao_page_counts.dart';
import 'zentao_pane_toggle.dart';
import 'zentao_product_popover.dart';

/// Top Viewport Header for ZenTao Bugs matching the task header style:
/// Interactive scope dropdown selector `[■] {productTitle} ▾`, caption (Bugs · [count]),
/// and primary + New bug button.
class ZentaoBugSectionHeader extends ConsumerStatefulWidget {
  const ZentaoBugSectionHeader({
    super.key,
    required this.account,
    required this.location,
  });

  final Account account;
  final ToolLocation location;

  @override
  ConsumerState<ZentaoBugSectionHeader> createState() =>
      _ZentaoBugSectionHeaderState();
}

class _ZentaoBugSectionHeaderState
    extends ConsumerState<ZentaoBugSectionHeader> {
  final MenuController _menuController = MenuController();

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final c = context.colors;
    final s = context.spacing;

    // The selection is app-wide: this board's only while it matches.
    final pickedProduct = ref.watch(selectedZenTaoProductProvider);
    final productPicked =
        pickedProduct?.accountId == widget.account.id &&
        pickedProduct?.productId == widget.location.scopeId;
    final scopeTitle = ref.watch(
      zentaoScopeTitleProvider((
        accountId: widget.account.id,
        scopeId: widget.location.scopeId,
        bugs: true,
      )),
    );
    // Only until the section has picked a product.
    final displayTitle = scopeTitle ?? l.fieldProduct;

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
                ZenTaoProductPopover(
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
            const ZenTaoPageCountsLine(bugs: true),
            const Spacer(),
            ZenTaoNewTicketButton(
              label: l.newBug,
              onPressed: () => ref
                  .read(appNavProvider.notifier)
                  .openEditor(
                    NewBugRoute(
                      accountId: widget.account.id,
                      productId: productPicked
                          ? widget.location.scopeId ?? '0'
                          : '0',
                    ),
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/adapters/provider_adapter.dart';
import '../../../../core/domain/entities/account.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/settings/app_settings.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/pick_recent_scopes.dart';
import '../providers/zentao_board_providers.dart';
import '../providers/zentao_recent_scopes_providers.dart';
import '../util/select_bug_board_product.dart';
import '../widgets/zentao_product_popover.dart';
import 'zentao_module_tree_section.dart';
import 'zentao_pane_rows.dart';
import 'zentao_recent_section.dart';
import 'zentao_scope_picker_row.dart';

/// The Bugs side panel: the pinned products (and the open one), a picker for
/// any other, the products opened lately, then the open product's module
/// tree, which narrows the board like ZenTao's own.
class ZentaoBugModulePane extends ConsumerWidget {
  const ZentaoBugModulePane({
    super.key,
    required this.account,
    required this.location,
  });

  final Account account;
  final ToolLocation location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final s = context.spacing;
    final products =
        ref.watch(zentaoProductsProvider(account.id)).asData?.value ?? const [];
    final pinned = ref.watch(
      appSettingsProvider.select((s) => s.pinnedProjects),
    );
    bool isPinned(ProviderProduct p) => pinned.contains(_pinKey(account, p));
    // The pinned ones in their own order, so opening one never reorders
    // them; an open product that is not pinned shows above them.
    final rows = [
      ...products.where((p) => p.id == location.scopeId && !isPinned(p)),
      ...products.where(isPinned),
    ];
    final byId = {for (final p in products) p.id: p};
    final recent = const PickRecentScopes()([
      for (final id in ref.watch(zentaoRecentProductIdsProvider(account.id)))
        ?byId[id],
    ], shown: rows.contains);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.symmetric(horizontal: s.md, vertical: s.xl),
            children: [
              ZenTaoPaneHeading(l.zentaoProductsGroup),
              for (final p in rows)
                _ProductRow(
                  account: account,
                  product: p,
                  selected: p.id == location.scopeId,
                ),
              ZenTaoScopePickerRow(
                label: l.zentaoOtherProducts,
                popover: (close) =>
                    ZenTaoProductPopover(account: account, onClose: close),
              ),
              ZenTaoRecentSection(
                rows: [
                  for (final p in recent)
                    _ProductRow(account: account, product: p, selected: false),
                ],
              ),
              SizedBox(height: s.xl),
              const ZenTaoModuleTreeSection(bugs: true),
            ],
          ),
        ),
      ],
    );
  }
}

/// How a product's pin is kept: `"accountId:productId"`.
String _pinKey(Account account, ProviderProduct p) => '${account.id}:${p.id}';

/// A product in the pane, pinned, open or opened lately: a click opens its
/// bugs, the pin on hover keeps it in the list above.
class _ProductRow extends ConsumerWidget {
  const _ProductRow({
    required this.account,
    required this.product,
    required this.selected,
  });

  final Account account;
  final ProviderProduct product;
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = _pinKey(account, product);
    return ZenTaoPaneRow(
      label: product.name,
      icon: LucideIcons.box300,
      selected: selected,
      pinned: ref.watch(
        appSettingsProvider.select((s) => s.pinnedProjects.contains(key)),
      ),
      onPin: () =>
          ref.read(appSettingsProvider.notifier).togglePinnedProject(key),
      onTap: () => selectBugBoardProduct(ref, product),
    );
  }
}

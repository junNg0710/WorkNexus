import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/navigation/collapsed_panes.dart';
import '../../../../core/tools/tool_module.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../l10n/app_localizations.dart';

/// At the start of a ZenTao page's header: folds the side pane away, or
/// brings it back.
class ZenTaoPaneToggle extends ConsumerWidget {
  const ZenTaoPaneToggle({
    super.key,
    required this.accountId,
    required this.section,
  });

  final String accountId;
  final SectionId section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final key = paneKey(accountId, section);
    final folded = ref.watch(
      collapsedPanesProvider.select((keys) => keys.contains(key)),
    );
    return AppIconButton(
      icon: folded ? LucideIcons.panelLeftOpen300 : LucideIcons.panelLeft300,
      tooltip: folded ? l.paneExpand : l.paneCollapse,
      onPressed: () {
        final panes = ref.read(collapsedPanesProvider.notifier);
        folded ? panes.expand(key) : panes.collapse(key);
      },
    );
  }
}

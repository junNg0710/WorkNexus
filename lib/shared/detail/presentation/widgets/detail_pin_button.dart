import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../detail_placement.dart';

/// Pins the detail beside the list, or lets it slide over it again. Absent
/// where the window is too narrow for both.
class DetailPinButton extends ConsumerWidget {
  const DetailPinButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final placement = DetailPlacement.watch(context, ref);
    if (!placement.canPin) return const SizedBox.shrink();
    final l = AppL10n.of(context);
    return Padding(
      padding: EdgeInsetsDirectional.only(end: context.spacing.md),
      child: AppIconButton(
        outlined: true,
        icon: placement.pinned ? LucideIcons.pinOff300 : LucideIcons.pin300,
        tooltip: placement.pinned ? l.detailUnpin : l.detailPin,
        onPressed: () => ref.read(detailPinnedProvider.notifier).toggle(),
      ),
    );
  }
}

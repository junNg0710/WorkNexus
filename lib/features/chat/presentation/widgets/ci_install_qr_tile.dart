import 'package:flutter/material.dart';

import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_preview_colors.dart';
import '../../../../core/widgets/qr_code_view.dart';

/// An install code on its white panel, and under it, in [dot]'s colour,
/// where the phone gets the build from.
class CiInstallQrTile extends StatelessWidget {
  const CiInstallQrTile({
    super.key,
    required this.data,
    required this.label,
    required this.source,
    required this.dot,
  });

  /// What the code holds: the link it leads to.
  final String data;

  /// What a screen reader says for the code: the hint under the panel.
  final String label;
  final String source;
  final Color dot;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final z = context.sizes;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: kQrPaper,
        borderRadius: BorderRadius.circular(context.radii.md),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(s.lg, s.lg, s.lg, s.md),
        child: Column(
          spacing: s.sm,
          children: [
            QrCodeView(
              data: data,
              size: z.ciInstallQr,
              ink: kQrInk,
              paper: kQrPaper,
              semanticLabel: label,
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: s.sm,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                  child: SizedBox.square(dimension: z.severityDot),
                ),
                Flexible(
                  child: Text(
                    source,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.typography.bodySm.copyWith(
                      color: kQrInk,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

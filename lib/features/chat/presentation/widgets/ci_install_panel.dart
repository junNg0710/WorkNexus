import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/domain/entities/ci_upload.dart';
import '../../../../core/domain/value_objects/ci_job_link.dart';
import '../../../../core/platform/open_external.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_preview_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_popup_card.dart';
import '../../../../core/widgets/app_segmented_tabs.dart';
import '../../../../core/widgets/qr_code_view.dart';
import '../../../../l10n/app_localizations.dart';
import 'chat_snack.dart';
import 'ci_job_labels.dart';

/// A finished build's install codes, one platform at a time: a QR code a
/// tester's phone opens in Firebase App Distribution, the file, and links
/// to copy or download it.
class CiInstallPanel extends StatefulWidget {
  const CiInstallPanel({super.key, required this.link, required this.uploads});

  final CiJobLink link;

  /// The builds that have an install link.
  final List<CiUpload> uploads;

  @override
  State<CiInstallPanel> createState() => _CiInstallPanelState();
}

class _CiInstallPanelState extends State<CiInstallPanel> {
  var _shown = 0;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final c = context.colors;
    final s = context.spacing;
    final t = context.typography;
    final uploads = widget.uploads;
    if (uploads.isEmpty) return const SizedBox.shrink();
    final upload = uploads[_shown.clamp(0, uploads.length - 1)];
    final installUrl = upload.installUrl ?? '';
    final platform = ciPlatformName(l, upload.platform ?? '');
    return SizedBox(
      width: context.sizes.ciInstallPanel,
      child: AppPopupCard(
        padding: EdgeInsets.all(s.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: s.md,
          children: [
            if (uploads.length > 1)
              AppSegmentedTabs(
                tabs: [
                  for (final (i, u) in uploads.indexed)
                    AppSegmentedTab(
                      label: ciPlatformName(l, u.platform ?? u.file),
                      active: i == _shown,
                      onTap: () => setState(() => _shown = i),
                    ),
                ],
              ),
            _QrTile(url: installUrl, label: l.ciInstallQr(platform)),
            Row(
              spacing: s.md,
              children: [
                Expanded(
                  child: Text(
                    upload.file,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodySm.copyWith(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            Text(
              upload.platform == 'ios' ? l.ciScanIos : l.ciScanAndroid,
              style: t.bodySm.copyWith(color: c.textSecondary),
            ),
            Row(
              spacing: s.md,
              children: [
                Expanded(
                  child: AppButton.filledNeutral(
                    onPressed: () => _copy(context, installUrl),
                    child: Text(l.ciCopyLink),
                  ),
                ),
                Expanded(
                  child: AppButton.filledNeutral(
                    // The server has no file link of its own: its artifacts
                    // page has the files.
                    onPressed: () => openLinkExternally(
                      ciJobWebUrl(widget.link, page: 'artifacts'),
                    ),
                    child: Text(l.ciDownloadHere, maxLines: 1),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _copy(BuildContext context, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      showChatSnack(context, AppL10n.of(context).chatLinkCopied);
    }
  }
}

/// The code on its white tile, with where it installs from under it.
class _QrTile extends StatelessWidget {
  const _QrTile({required this.url, required this.label});

  final String url;
  final String label;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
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
              data: url,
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
                  decoration: BoxDecoration(
                    color: context.colors.warning,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox.square(dimension: z.severityDot),
                ),
                Flexible(
                  child: Text(
                    l.ciFromFirebase,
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

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entities/ci_job.dart';
import '../../../../core/domain/value_objects/ci_job_link.dart';
import '../../../../core/platform/open_external.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_popup_card.dart';
import '../../../../core/widgets/quick_settings_segmented.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/choose_ci_install.dart';
import '../../domain/usecases/list_ci_install_options.dart';
import '../../domain/value_objects/ci_install_option.dart';
import '../providers/ci_install_picks.dart';
import 'chat_snack.dart';
import 'ci_install_qr_tile.dart';
import 'ci_job_labels.dart';

/// A finished build's Install, one code at a time: the platform and where
/// the phone gets the build from (Firebase, or the CI server on its own
/// network) are toggles above it; the file, its size and how to scan it
/// below; then its link to copy and the file to download here. Opened again,
/// it shows what was picked last for this job.
class CiInstallPanel extends ConsumerWidget {
  const CiInstallPanel({
    super.key,
    required this.link,
    required this.job,
    this.lanOrigin,
  });

  final CiJobLink link;
  final CiJob job;

  /// Where a phone on the server's network reaches it, when it says.
  final String? lanOrigin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final c = context.colors;
    final s = context.spacing;
    final t = context.typography;
    final key = ciJobWebUrl(link);
    final options = const ListCiInstallOptions()(
      job,
      link,
      lanOrigin: lanOrigin,
    );
    final pick = ref.watch(ciInstallPicksProvider.select((m) => m[key]));
    final choice = const ChooseCiInstall()(
      options,
      pick ?? (platform: null, source: null),
    );
    if (choice == null) return const SizedBox.shrink();
    final (:option, :source, link: target) = choice;
    final firebase = source == CiInstallSource.firebase;
    final hint = switch ((source, option.platform == 'ios')) {
      (CiInstallSource.firebase, false) => l.ciScanAndroid,
      (CiInstallSource.firebase, true) => l.ciScanIos,
      (CiInstallSource.local, false) => l.ciScanLocalAndroid,
      (CiInstallSource.local, true) => l.ciScanLocalIos,
    };
    CiInstallPicks picks() => ref.read(ciInstallPicksProvider.notifier);
    return SizedBox(
      width: context.sizes.ciInstallPanel,
      child: AppPopupCard(
        padding: EdgeInsets.all(s.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: s.md,
          children: [
            Row(
              spacing: s.md,
              children: [
                Expanded(
                  child: QuickSettingsSegmented<String>(
                    value: option.platform,
                    options: {
                      for (final o in options)
                        o.platform: ciPlatformName(l, o.platform),
                    },
                    onChanged: (platform) =>
                        picks().pick(key, platform: platform),
                  ),
                ),
                Expanded(
                  child: QuickSettingsSegmented<CiInstallSource>(
                    value: source,
                    options: {
                      CiInstallSource.firebase: l.ciSourceFirebase,
                      CiInstallSource.local: l.ciSourceLocal,
                    },
                    disabled: {
                      if (option.firebaseUrl == null) CiInstallSource.firebase,
                      if (option.localUrl == null) CiInstallSource.local,
                    },
                    onChanged: (source) => picks().pick(key, source: source),
                  ),
                ),
              ],
            ),
            CiInstallQrTile(
              data: target,
              label: hint,
              source: firebase ? l.ciFromFirebase : l.ciFromLocal(link.host),
              dot: firebase ? c.warning : c.ci,
            ),
            Row(
              spacing: s.md,
              children: [
                Expanded(
                  child: Text(
                    option.file,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodySm.copyWith(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (option.size case final size?)
                  Text(
                    ciFileSize(size),
                    style: t.bodySm.copyWith(color: c.textSecondary),
                  ),
              ],
            ),
            // The code says the same to a screen reader.
            ExcludeSemantics(
              child: Text(
                hint,
                style: t.bodySm.copyWith(color: c.textSecondary),
              ),
            ),
            Row(
              spacing: s.md,
              children: [
                Expanded(
                  child: AppButton.filledNeutral(
                    onPressed: () => _copy(context, target),
                    child: Text(l.ciCopyLink),
                  ),
                ),
                Expanded(
                  child: AppButton.filledNeutral(
                    // Without the file in the server's list, its artifacts
                    // page has what there is.
                    onPressed: () => openLinkExternally(
                      option.fileUrl ?? ciJobWebUrl(link, page: 'artifacts'),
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

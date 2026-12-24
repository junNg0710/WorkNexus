import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ci_job.dart';
import '../../../../core/domain/value_objects/ci_job_link.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/platform/open_external.dart';
import '../../../../core/tools/ci_jobs.dart';
import '../../../../core/widgets/app_confirm_dialog.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/list_ci_job_actions.dart';
import 'chat_snack.dart';
import 'ci_job_labels.dart';

/// An action's label on the card.
String ciActionLabel(AppL10n l, CiJobAction action) => switch (action.kind) {
  CiJobActionKind.install => l.ciInstall,
  CiJobActionKind.viewLog => l.ciViewLog,
  CiJobActionKind.runNow => l.ciRunNow,
  CiJobActionKind.download => l.ciDownload(action.file ?? ''),
  CiJobActionKind.copyInstallLink => l.ciCopyInstallLink,
  CiJobActionKind.openInCi => l.ciOpenInCi,
  CiJobActionKind.runAgain => l.ciRunAgain,
  CiJobActionKind.copyLink => l.ciCopyLink,
  CiJobActionKind.cancel => l.ciCancelBuild,
  CiJobActionKind.retry => l.ciRetry,
};

IconData ciActionGlyph(CiJobActionKind kind) => switch (kind) {
  CiJobActionKind.install => LucideIcons.qrCode300,
  CiJobActionKind.viewLog => LucideIcons.scrollText300,
  CiJobActionKind.runNow => LucideIcons.play300,
  CiJobActionKind.download => LucideIcons.download300,
  CiJobActionKind.copyInstallLink ||
  CiJobActionKind.copyLink => LucideIcons.link300,
  CiJobActionKind.openInCi => LucideIcons.externalLink300,
  CiJobActionKind.runAgain || CiJobActionKind.retry => LucideIcons.rotateCw300,
  CiJobActionKind.cancel => LucideIcons.circleStop300,
};

/// Does [action] for the job [url] links to: opens its pages (in the CI/CD
/// mini app when one is set up for its site), copies its links, or asks the
/// server to run, retry or cancel it after the person confirms. The install
/// codes are the card's to show.
Future<void> runCiJobAction(
  BuildContext context,
  WidgetRef ref, {
  required String url,
  required CiJobLink link,
  required CiJob job,
  required CiJobAction action,
}) async {
  final l = AppL10n.of(context);
  final build = ciBuildName(l, job);
  switch (action.kind) {
    case CiJobActionKind.install:
      return;
    case CiJobActionKind.viewLog || CiJobActionKind.openInCi:
      await openLinkExternally(ciJobWebUrl(link));
    case CiJobActionKind.download:
      // A file the server lists comes straight from it; one it does not
      // (only on Firebase) is on its artifacts page, if anywhere.
      final file = action.file;
      await openLinkExternally(
        file != null && job.files.containsKey(file)
            ? ciJobFileUrl(link, file)
            : ciJobWebUrl(link, page: 'artifacts'),
      );
    case CiJobActionKind.copyInstallLink:
      await _copy(
        context,
        [for (final upload in job.uploads) ?upload.installUrl].join('\n'),
      );
    case CiJobActionKind.copyLink:
      await _copy(context, url);
    case CiJobActionKind.runAgain || CiJobActionKind.retry:
      await _command(
        context,
        ref,
        url: url,
        command: CiJobCommand.retry,
        title: l.ciConfirmRetryTitle(build),
        message: l.ciConfirmRetryBody,
        confirm: ciActionLabel(l, action),
        done: l.ciRetried,
      );
    case CiJobActionKind.runNow:
      await _command(
        context,
        ref,
        url: url,
        command: CiJobCommand.promote,
        title: l.ciConfirmPromoteTitle(build),
        message: l.ciConfirmPromoteBody,
        confirm: l.ciRunNow,
        done: l.ciPromoted,
      );
    case CiJobActionKind.cancel:
      await _command(
        context,
        ref,
        url: url,
        command: CiJobCommand.cancel,
        title: l.ciConfirmCancelTitle(build),
        message: l.ciConfirmCancelBody,
        confirm: l.ciCancelBuild,
        done: l.ciCancelled,
        destructive: true,
      );
  }
}

Future<void> _copy(BuildContext context, String text) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) {
    showChatSnack(context, AppL10n.of(context).chatLinkCopied);
  }
}

/// Asks first, then has the server do [command]; says how it went.
Future<void> _command(
  BuildContext context,
  WidgetRef ref, {
  required String url,
  required CiJobCommand command,
  required String title,
  required String message,
  required String confirm,
  required String done,
  bool destructive = false,
}) async {
  final jobs = ref.read(ciJobsProvider);
  if (jobs == null) return;
  final sure = await AppConfirmDialog.show(
    context,
    title: title,
    message: message,
    confirmLabel: confirm,
    destructive: destructive,
  );
  if (!sure || !context.mounted) return;
  final result = await jobs.run(url, command);
  if (!context.mounted) return;
  switch (result.failureOrNull) {
    case final Failure failure:
      showChatFailure(context, failure);
    case null:
      showChatSnack(context, done);
  }
}

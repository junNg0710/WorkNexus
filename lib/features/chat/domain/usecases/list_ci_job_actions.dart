import '../../../../core/domain/entities/ci_job.dart';
import '../../../../core/domain/entities/ci_upload.dart';
import '../../../../core/domain/value_objects/ci_job_link.dart';
import '../../../../core/domain/value_objects/ci_job_state.dart';
import 'list_ci_install_options.dart';

/// What can be done with a CI job from its card.
enum CiJobActionKind {
  /// Show the codes to install its builds from.
  install,
  viewLog,

  /// Run it before the others waiting.
  runNow,

  /// One of its builds, from the CI server.
  download,
  copyInstallLink,
  openInCi,

  /// Start a finished job again.
  runAgain,
  copyLink,
  cancel,

  /// Start a failed or cancelled job again.
  retry,
}

/// One action; [upload] says which build a [CiJobActionKind.download] is.
typedef CiJobAction = ({CiJobActionKind kind, CiUpload? upload});

/// The button a CI job's card shows ([main]) and the rest under "…".
typedef CiJobActions = ({CiJobAction? main, List<CiJobAction> more});

/// A CI job card's actions for where the job is: a finished build to
/// install (from Firebase or the CI server [link] points to), a running or
/// failed one's log to read, a waiting one to run first.
class ListCiJobActions {
  const ListCiJobActions();

  static CiJobAction _of(CiJobActionKind kind, [CiUpload? upload]) =>
      (kind: kind, upload: upload);

  CiJobActions call(CiJob job, CiJobLink link) {
    final installable = const ListCiInstallOptions()(job, link).isNotEmpty;
    final uploaded = job.uploads.any((u) => u.installUrl != null);
    return switch (job.state) {
      CiJobState.succeeded => (
        main: installable ? _of(CiJobActionKind.install) : null,
        more: [
          for (final upload in job.uploads)
            _of(CiJobActionKind.download, upload),
          if (uploaded) _of(CiJobActionKind.copyInstallLink),
          _of(CiJobActionKind.openInCi),
          _of(CiJobActionKind.runAgain),
        ],
      ),
      CiJobState.running || CiJobState.queued => (
        main: _of(
          job.state == CiJobState.queued
              ? CiJobActionKind.runNow
              : CiJobActionKind.viewLog,
        ),
        more: [
          _of(CiJobActionKind.openInCi),
          _of(CiJobActionKind.copyLink),
          _of(CiJobActionKind.cancel),
        ],
      ),
      CiJobState.failed || CiJobState.cancelled => (
        main: _of(CiJobActionKind.viewLog),
        more: [
          _of(CiJobActionKind.retry),
          _of(CiJobActionKind.openInCi),
          _of(CiJobActionKind.copyLink),
        ],
      ),
    };
  }
}

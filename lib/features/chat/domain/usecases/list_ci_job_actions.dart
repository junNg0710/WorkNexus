import '../../../../core/domain/entities/ci_job.dart';
import '../../../../core/domain/value_objects/ci_build_file.dart';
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

  /// One of the files it built, from the CI server.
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

/// One action; [file] says which build a [CiJobActionKind.download] is.
typedef CiJobAction = ({CiJobActionKind kind, String? file});

/// The button a CI job's card shows ([main]) and the rest under "…".
typedef CiJobActions = ({CiJobAction? main, List<CiJobAction> more});

/// A CI job card's actions for where the job is: a finished build to
/// install (from Firebase or the CI server [link] points to), a running or
/// failed one's log to read, a waiting one to run first.
class ListCiJobActions {
  const ListCiJobActions();

  static CiJobAction _of(CiJobActionKind kind, [String? file]) =>
      (kind: kind, file: file);

  CiJobActions call(CiJob job, CiJobLink link) {
    final installable = const ListCiInstallOptions()(job, link).isNotEmpty;
    final uploaded = job.uploads.any((u) => u.installUrl != null);
    // Each app it built, an unsigned one included: the server's own list,
    // then any only on Firebase.
    final built = {
      ...job.files.keys,
      ...job.uploads.map((u) => u.file),
    }.where((file) => ciFilePlatform(file) != null);
    return switch (job.state) {
      CiJobState.succeeded => (
        main: installable ? _of(CiJobActionKind.install) : null,
        more: [
          for (final file in built) _of(CiJobActionKind.download, file),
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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../domain/entities/ci_job.dart';
import '../error/result.dart';

/// What a CI job link shows as. Not [known]: no CI server is set up for its
/// host, or the job could not be read and none is kept, so it is shown as an
/// ordinary page. Known without a [job]: it is being read.
typedef CiJobPreview = ({bool known, CiJob? job});

/// What can be asked of a CI job from its card.
enum CiJobCommand {
  /// Start the same job again (after it finished).
  retry,

  /// Stop it while it waits or runs.
  cancel,

  /// Run it before the others waiting.
  promote,
}

/// The CI jobs links in a chat point to, for the chat to show and act on.
/// The CI feature provides it (see `main.dart`); without one, a job link is
/// an ordinary page.
abstract interface class CiJobs {
  /// The job [url] links to, kept up to date while it is watched: read again
  /// while it waits or runs, and only then.
  ProviderListenable<CiJobPreview> preview(String url);

  /// The address of the CI server set up for the job [url] links to
  /// (`https://ci.example.com`): its web app, and where it serves the job's
  /// files. A link to it may name another scheme or port. Null while it is
  /// read, or when no server is set up for the link.
  ProviderListenable<String?> origin(String url);

  /// Where a phone on that server's own network reaches it
  /// (`http://192.168.1.20:8080`), when the server says: for the code that
  /// has a phone there fetch a build. Read once a run; null until then, or
  /// when no server is set up for the link or it gives no such address.
  ProviderListenable<String?> lanOrigin(String url);

  /// Asks the server to do [command] with the job [url] links to.
  Future<Result<void>> run(String url, CiJobCommand command);
}

/// Null until the CI feature is wired in.
final ciJobsProvider = Provider<CiJobs?>((ref) => null);

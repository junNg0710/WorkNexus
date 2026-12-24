import '../../../../core/domain/entities/ci_job.dart';
import '../../../../core/error/result.dart';
import '../../../../core/tools/ci_jobs.dart';
import '../entities/ci_server.dart';

/// The jobs of a CI server: kept on this computer, so a card shows the last
/// known state at once, and read from the server when asked.
abstract class CiJobRepository {
  /// The job as last read in this session, without waiting; null when it was
  /// not read yet.
  CiJob? cached(CiServer server, String id);

  /// The job as kept on this computer, then each time it changes; null while
  /// none is kept.
  Stream<CiJob?> watch(CiServer server, String id);

  /// Reads the job from the server and keeps it. Skipped when it was read
  /// less than [fresh] ago.
  Future<Result<void>> refresh(
    CiServer server,
    String id, {
    Duration fresh = Duration.zero,
  });

  /// Asks the server to do [command] with the job, then reads it again.
  Future<Result<void>> run(CiServer server, String id, CiJobCommand command);
}

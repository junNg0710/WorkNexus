import '../../../../core/domain/value_objects/ci_job_link.dart';
import '../entities/ci_server.dart';

/// Whether a job link points to the set-up [server]: the same host, whatever
/// the scheme or port (its web app and its API may be served apart). The
/// link names the job only: the server is always asked at its own address.
class MatchCiServer {
  const MatchCiServer();

  bool call(CiServer server, CiJobLink link) =>
      Uri.tryParse(server.baseUrl)?.host.toLowerCase() == link.host;
}

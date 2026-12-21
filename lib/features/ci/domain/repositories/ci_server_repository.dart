import '../../../../core/error/result.dart';
import '../entities/ci_server.dart';
import '../value_objects/ci_server_network.dart';

/// Where the CI server's address and key are kept (the key in the system's
/// secure storage).
abstract class CiServerRepository {
  /// The saved server; null when none was set up.
  Future<Result<CiServer?>> load();

  Future<Result<void>> save(CiServer server);

  Future<Result<void>> clear();

  /// Whether [server] answers, before it is saved.
  Future<Result<void>> check(CiServer server);

  /// What [server] says of its own network.
  Future<Result<CiServerNetwork>> network(CiServer server);
}

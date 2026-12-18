import '../../../../core/error/result.dart';
import '../entities/zentao_search_hit.dart';
import '../entities/zentao_server_match.dart';

/// ZenTao's own search, for what this device has not synced: the server
/// searches every bug, task, story and document the user may see, their
/// text included.
abstract interface class ZenTaoServerSearch {
  /// What [accountId]'s server finds for [words], best first.
  Future<Result<List<ZenTaoServerMatch>>> find(String accountId, String words);

  /// [match] as kept on this device: fetched from the server and stored
  /// first when the device has no copy yet.
  Future<Result<ZenTaoSearchHit>> load(ZenTaoServerMatch match);
}

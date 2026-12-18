import 'package:freezed_annotation/freezed_annotation.dart';

part 'zentao_server_match.freezed.dart';

/// Something ZenTao's own search found on [accountId]'s server: a bug, task
/// or story ([type] `bug`, `task`, `story`) or a document (`doc`), number
/// [id]. Only where it is: what it says comes from the copy kept on this
/// device (the server's search index holds a lossy copy of the text).
@freezed
abstract class ZenTaoServerMatch with _$ZenTaoServerMatch {
  const factory ZenTaoServerMatch({
    required String accountId,
    required String type,
    required String id,
  }) = _ZenTaoServerMatch;
}

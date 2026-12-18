import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../entities/zentao_search_hit.dart';
import '../repositories/zentao_doc_repository.dart';

/// The cached documents Spotlight searches, and the first [failure] when an
/// account's could not be read (the other accounts' still count).
typedef ZenTaoDocSearchSource = ({List<ZenTaoDocHit> docs, Failure? failure});

/// Gathers the cached documents of every searched account for Spotlight.
class ListZenTaoSearchDocs {
  const ListZenTaoSearchDocs(this._docs);

  final ZenTaoDocRepository _docs;

  Future<ZenTaoDocSearchSource> call(List<String> accountIds) async {
    final docs = <ZenTaoDocHit>[];
    Failure? failure;
    for (final id in accountIds) {
      switch (await _docs.cachedDocs(id)) {
        case Ok(:final value):
          docs.addAll([
            for (final (:doc, :libName) in value)
              ZenTaoDocHit(accountId: id, doc: doc, libName: libName),
          ]);
        case Err(failure: final f):
          failure ??= f;
      }
    }
    return (docs: docs, failure: failure);
  }
}

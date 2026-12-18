import 'zentao_client.dart';

/// ZenTao's global search (`search-index`): what the server's search index
/// holds that matches some words, across bugs, tasks, stories, documents and
/// more. REST v1 has no search; this is the classic page, read as JSON.
class ZenTaoSearchRemote {
  const ZenTaoSearchRemote(this._client);

  final ZenTaoClient _client;

  /// The first page of matches for [words] (the server pages by ten), best
  /// first.
  Future<Object?> search(String words) =>
      _client.getClassicJson('search-index', {'words': words});
}

/// A web address, without trailing punctuation that ends the sentence and
/// without the `]` closing a Markdown link text (`[url](url)`); brackets
/// inside an address come in pairs (`?label[]=bug`, `http://[::1]`) and stay.
const kWebLinkPattern =
    r'https?://(?:\[[^\s<>()\[\]]*\]|[^\s<>()\[\]])*'
    r'(?:\[[^\s<>()\[\]]*\]|[^\s<>()\[\].,;:!?'
    "'"
    r'"])';

// Compiled once: this runs per bubble on every build.
final _url = RegExp(kWebLinkPattern);

/// Every web address in [text], in order, without repeats: one written twice
/// (as plain text and as a Markdown link, say) is one address, also when only
/// a trailing slash or an `#anchor` tells the two apart; a web app's route
/// after `#/` is a page of its own.
List<String> chatUrls(String text) {
  final seen = <String>{};
  return [
    for (final m in _url.allMatches(text))
      if (seen.add(_sameAddress(m[0]!))) m[0]!,
  ];
}

String _sameAddress(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return url;
  final path = uri.path.endsWith('/') && uri.path.length > 1
      ? uri.path.substring(0, uri.path.length - 1)
      : uri.path;
  // A web app's own page (`#/jobs/42`) is another page; an anchor is not.
  final route = uri.fragment.startsWith('/') ? '#${uri.fragment}' : '';
  return '${uri.scheme}://${uri.authority.toLowerCase()}$path'
      '${uri.hasQuery ? '?${uri.query}' : ''}$route';
}

/// What YouTube calls itself.
const kYouTubeName = 'YouTube';

/// YouTube's address, as a card names the site.
const kYouTubeHost = 'youtube.com';

/// Whether [url] is on YouTube.
bool isYouTubeLink(Uri url) {
  final host = url.host.toLowerCase();
  return host == 'youtu.be' ||
      host == 'youtube.com' ||
      host.endsWith('.youtube.com');
}

/// Whether [url] is one YouTube video, rather than a channel or a search.
bool isYouTubeVideo(Uri url) {
  if (!isYouTubeLink(url)) return false;
  final path = url.pathSegments.where((p) => p.isNotEmpty).toList();
  if (path.isEmpty) return false;
  if (url.host.toLowerCase() == 'youtu.be') return true;
  return path.first == 'watch'
      ? url.queryParameters['v']?.isNotEmpty ?? false
      : path.length > 1 &&
            const {'shorts', 'live', 'embed', 'v'}.contains(path.first);
}

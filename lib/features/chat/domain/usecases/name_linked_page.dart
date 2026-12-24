/// A linked page's address without `www.`, and what to call the page.
typedef LinkedPageName = ({String host, String title});

/// Names a page a message links: its own [title] when it has one that says
/// more than its address; else the address's path (`mobile/release-4-8`),
/// or its host when it has no path. The message shows the full address
/// already, so the card never shows it twice.
class NameLinkedPage {
  const NameLinkedPage();

  LinkedPageName call(String url, {String? title}) {
    final uri = Uri.tryParse(url.trim());
    final host = _host(uri, url);
    final given = title?.trim() ?? '';
    if (given.isNotEmpty && _bare(given) != _bare(url)) {
      return (host: host, title: given);
    }
    final path = _trimSlashes(uri?.path ?? '');
    return (host: host, title: path.isEmpty ? host : _decoded(path));
  }

  static String _host(Uri? uri, String url) {
    final host = uri?.host.toLowerCase() ?? '';
    if (host.isEmpty) return url;
    return host.startsWith('www.') ? host.substring(4) : host;
  }

  /// An address as people read it: without its scheme, `www.` or a final
  /// slash.
  static String _bare(String text) {
    var bare = text.trim().toLowerCase();
    bare = bare.replaceFirst(RegExp('^[a-z][a-z0-9+.-]*://'), '');
    if (bare.startsWith('www.')) bare = bare.substring(4);
    return _trimSlashes(bare);
  }

  static String _trimSlashes(String text) =>
      text.replaceAll(RegExp(r'^/+|/+$'), '');

  /// `%20` and the like as the characters they stand for; a path with a
  /// broken escape is shown as it was written.
  static String _decoded(String path) {
    try {
      return Uri.decodeComponent(path);
    } on ArgumentError {
      return path;
    } on FormatException {
      return path;
    }
  }
}

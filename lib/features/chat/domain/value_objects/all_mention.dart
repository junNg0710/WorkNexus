import 'web_links.dart';

/// `@all`, `@All` or `@ALL` standing on its own: how a group message calls
/// everyone in it. Both the official client and ours send it as plain text,
/// never as a `[@Name](@#id)` link. Not when it is part of a word, an e-mail
/// address or a path (`team@all.vn`, `/@all`): a letter (Vietnamese ones
/// too), `@`, `.`, `/` or `-` right before it, or a letter right after it,
/// make it something else.
const kAllMentionPattern =
    r'(?<![\w\u00C0-\u024F\u0300-\u036F\u1E00-\u1EFF@./\\-])@(?:all|All|ALL)'
    r'(?![\w\u00C0-\u024F\u0300-\u036F\u1E00-\u1EFF@-]|\.\w)';

final allMentionPattern = RegExp(kAllMentionPattern);

/// Code, Markdown links and web addresses: an `@all` inside one calls
/// nobody.
final _quoted = RegExp(
  r'```[\s\S]*?(?:```|$)|`[^`\n]*`|\[[^\]\n]*\]\([^)\s]*\)|' + kWebLinkPattern,
);

/// Where [text] calls everyone, in order, leaving out what is in code, a
/// link or a web address.
List<({int start, int end})> allMentionsIn(String text) {
  if (!text.contains('@')) return const [];
  final found = allMentionPattern.allMatches(text).toList();
  if (found.isEmpty) return const [];
  final quoted = _quoted.allMatches(text).toList();
  return [
    for (final m in found)
      if (!quoted.any((q) => m.start < q.end && m.end > q.start))
        (start: m.start, end: m.end),
  ];
}

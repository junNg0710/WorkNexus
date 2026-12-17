import 'markdown_normalize.dart';

/// Marks of their own around a word in Markdown source; characters of the
/// private use area, which no message has.
const String _open = '\u{E020}';
const String _close = '\u{E021}';

/// What [wrapMarkdownWords] put around a word, as group 1.
final markdownWordPattern = RegExp('$_open([^$_close]*)$_close');

/// Parts of the source whose text is not simply shown: code, formulas, links
/// and tags, and what starts a line as a list, a heading or a table's rule.
///
/// A formula, link or tag never closed is given up on early: a message full of them
/// would hold up every frame the search redraws it in.
final _notText = RegExp(
  r'(?:^|\n)[ \t>]*(?<fence>```+|~~~+)[\s\S]*?(?:\n[ \t>]*\k<fence>|$(?![\s\S]))'
  r'|(?<ticks>`+)(?!`)[\s\S]*?(?<!`)\k<ticks>(?!`)'
  r'|\\\([\s\S]{0,1000}?\\\)|\\\[[\s\S]{0,1000}?\\\]'
  r'|!?(?<!\\)'
  '$markdownLinkLabel\\([^)\\n]{0,2000}\\)'
  r'|<[^<>\n]*>|\bhttps?://\S+|\bwww\.\S+|&#?\w+;'
  r'|^[ \t>]*(?:(?:[-*+]|\d+[.)]|#{1,6})(?:[ \t]+\[[ xX]\])?[ \t]+)+'
  r'|^[ \t]*(?:\d+[.)]|[-*+])$'
  r'|^[ \t|:=+-]+$',
  multiLine: true,
);

/// A word with any of these may be formatting; it is left alone.
final _formatting = RegExp(r'[*`~|<>\[\]\\\n$]|(?<!\w)_|_(?!\w)');

/// Wraps [words] in Markdown [source] wherever they are text, for
/// [markdownWordPattern] to find while it is drawn. What the source says, and
/// how it is formatted, stays the same; text inside links and code is for
/// what draws those to mark.
String wrapMarkdownWords(String source, RegExp words) {
  final skip = _notText.allMatches(source).iterator;
  var next = skip.moveNext() ? skip.current : null;
  final out = StringBuffer();
  var at = 0;
  for (final m in words.allMatches(source)) {
    while (next != null && next.end <= m.start) {
      next = skip.moveNext() ? skip.current : null;
    }
    final word = m[0]!;
    if (word.isEmpty ||
        (next != null && next.start < m.end) ||
        (m.start > 0 && source[m.start - 1] == r'\') ||
        _formatting.hasMatch(word)) {
      continue;
    }
    out
      ..write(source.substring(at, m.start))
      ..write('$_open$word$_close');
    at = m.end;
  }
  out.write(source.substring(at));
  return out.toString();
}

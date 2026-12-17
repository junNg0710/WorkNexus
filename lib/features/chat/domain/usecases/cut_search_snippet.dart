/// A piece of a found message's text; [hit] when it is what was searched for.
typedef SearchSnippetPart = ({String text, bool hit});

/// The part of a message's text around the first match of a search, so one
/// far into a long message is seen too: starts and ends with "…" where text
/// is left out.
class CutSearchSnippet {
  const CutSearchSnippet();

  /// A first match further in than this leaves out what is before it, but
  /// for about [_lead] characters.
  static const _far = 60;
  static const _lead = 30;

  /// More than three lines of the results take.
  static const _length = 180;

  List<SearchSnippetPart> call(String text, RegExp? words) {
    final found = [
      if (words != null)
        for (final m in words.allMatches(text))
          if (m.end > m.start) m,
    ];
    final first = found.isEmpty ? 0 : found.first.start;
    final from = first > _far ? _wordStart(text, first - _lead) : 0;
    final to = text.length - from > _length
        ? _wordEnd(text, from + _length)
        : text.length;
    final parts = <SearchSnippetPart>[if (from > 0) (text: '…', hit: false)];
    var at = from;
    for (final m in found) {
      if (m.start >= to) break;
      final end = m.end < to ? m.end : to;
      if (m.start > at) {
        parts.add((text: text.substring(at, m.start), hit: false));
      }
      parts.add((text: text.substring(m.start, end), hit: true));
      at = end;
    }
    if (at < to) parts.add((text: text.substring(at, to), hit: false));
    if (to < text.length) parts.add((text: '…', hit: false));
    return parts;
  }

  /// After the last space up to [at]; a word that started long before (an
  /// address) is cut at [at].
  static int _wordStart(String text, int at) {
    final space = text.lastIndexOf(' ', at);
    return space < at - _lead ? _between(text, at) : space + 1;
  }

  static int _wordEnd(String text, int at) {
    final space = text.lastIndexOf(' ', at);
    return space < at - _lead ? _between(text, at) : space;
  }

  /// [at], or one before it: never inside a character of two code units.
  static int _between(String text, int at) {
    final unit = text.codeUnitAt(at);
    return unit >= 0xDC00 && unit < 0xE000 ? at - 1 : at;
  }
}

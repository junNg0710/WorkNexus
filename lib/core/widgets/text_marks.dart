import 'package:flutter/widgets.dart';

/// Marks [words] wherever they are in a text, as a search does: drawn in
/// [style] over the text's own.
@immutable
class TextMarks {
  const TextMarks({required this.words, required this.style});

  final RegExp words;
  final TextStyle style;

  /// [text] cut where the words start and end.
  List<TextSpan> cut(String text) => on([TextSpan(text: text)]);

  /// [pieces] of one text, cut where the words start and end; words that go
  /// on from one piece into the next are marked in both.
  List<TextSpan> on(List<TextSpan> pieces) {
    final text = pieces.map((p) => p.text ?? '').join();
    final found = [
      for (final m in words.allMatches(text))
        if (m.end > m.start) m,
    ];
    if (found.isEmpty) return pieces;
    final out = <TextSpan>[];
    var next = 0;
    var at = 0;
    for (final piece in pieces) {
      final end = at + (piece.text ?? '').length;
      while (at < end) {
        while (next < found.length && found[next].end <= at) {
          next++;
        }
        final match = next < found.length ? found[next] : null;
        final inside = match != null && match.start <= at;
        final stop = switch (match) {
          null => end,
          final m when inside => m.end < end ? m.end : end,
          final m => m.start < end ? m.start : end,
        };
        out.add(
          TextSpan(
            text: text.substring(at, stop),
            style: inside ? piece.style?.merge(style) ?? style : piece.style,
            recognizer: piece.recognizer,
          ),
        );
        at = stop;
      }
    }
    return out;
  }

  @override
  bool operator ==(Object other) =>
      other is TextMarks &&
      other.words.pattern == words.pattern &&
      other.style == style;

  @override
  int get hashCode => Object.hash(words.pattern, style);
}

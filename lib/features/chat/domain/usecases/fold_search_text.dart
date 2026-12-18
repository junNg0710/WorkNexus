import '../../../../core/util/fold_text.dart';
import 'decode_emoji.dart';
import 'parse_message_content.dart';

/// Reduces text to the form message search compares (see [FoldText]), with
/// mention and Markdown markup dropped from a message. SQLite's `LIKE` folds
/// case for ASCII only and never strips accents, so both the stored message
/// and the query go through this.
class FoldSearchText {
  const FoldSearchText();

  static const _decodeEmoji = DecodeEmoji();

  /// `[@Name](@#40)` → `@Name`.
  static final _mention = RegExp(r'\[@([^\]]+)\]\(@#\d+\)');

  /// `[label](url)` → `label url`.
  static final _link = RegExp(r'\[([^\]]*)\]\(([^)\s]*)\)');

  /// Markdown emphasis and code markers. `_` is kept: it is part of too many
  /// identifiers (`snake_case`) people search for.
  static final _markdownMarks = RegExp(r'[*~`]');

  static const _object = '\u{FFFC}';

  static const _fold = FoldText();

  /// The searchable text of a stored message, or null for one that is not
  /// text (an image or file row's content is a JSON payload).
  String? ofMessage(String contentType, String content) {
    if (contentType != 'plain' && contentType != 'text') return null;
    var text = ParseMessageContent.repairMentions(
      content.replaceAll(_object, ''),
    );
    text = text
        .replaceAllMapped(_mention, (m) => '@${m[1]}')
        .replaceAllMapped(_link, (m) => '${m[1]} ${m[2]}');
    if (contentType == 'text') text = text.replaceAll(_markdownMarks, '');
    return call(_decodeEmoji(text));
  }

  String call(String text) => _fold(text);
}

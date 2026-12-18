import 'strip_markdown.dart';

/// A text message on one line, as previews show it: a Markdown message
/// without its markup (see [StripMarkdown]), mentions as `@Name`, runs of
/// whitespace (line breaks too) as one space.
class PreviewMessageText {
  const PreviewMessageText();

  static final _mention = RegExp(r'\[@([^\]]+)\]\(@#\d+\)');
  static final _whitespace = RegExp(r'\s+');

  String call(String text, {required bool markdown}) =>
      (markdown ? const StripMarkdown()(text) : text)
          .replaceAllMapped(_mention, (m) => '@${m[1]}')
          .replaceAll(_whitespace, ' ')
          .trim();
}

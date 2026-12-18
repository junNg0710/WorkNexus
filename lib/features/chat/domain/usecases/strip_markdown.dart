/// Markdown reduced to its words for one-line previews: code fences, list
/// and heading markers, emphasis and plain link syntax are dropped. Mention
/// links (`[@Name](@#40)`) are kept, for the caller to show as `@Name`.
class StripMarkdown {
  const StripMarkdown();

  // Compiled once: previews run per bubble and per chat row on every build.
  static final _codeFence = RegExp(r'```[\s\S]*?```');
  static final _lineMarker = RegExp(
    r'^\s{0,3}(#{1,6}|[-*+]|\d+\.|>)\s+',
    multiLine: true,
  );
  static final _plainLink = RegExp(r'\[([^\]@][^\]]*)\]\((?!@#)[^)]*\)');
  static final _emphasis = RegExp(r'(\*\*|__|\*|~~|`)');

  String call(String text) => text
      .replaceAll(_codeFence, ' ')
      .replaceAll(_lineMarker, '')
      .replaceAllMapped(_plainLink, (m) => m[1] ?? '')
      .replaceAll(_emphasis, '');
}

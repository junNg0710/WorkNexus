/// Release notes as the app shows them (update dialog, What's new): GitHub's
/// generated notes without links to the repository, without who made each
/// change, and without the lines about the team-only feature, which only
/// the people it is offered to may know of.
class CleanReleaseNotes {
  const CleanReleaseNotes();

  /// Words of the team-only feature's old name and code name; a line with
  /// one is left out, as release notes reach everyone.
  static const _hiddenWords = [
    'thầy vô',
    'thay vo',
    'panic-switch',
    'panic switch',
  ];

  static final _author = RegExp(r'\s+by\s+@[\w-]+(\s+in\s+\S+)?');
  static final _githubLink = RegExp(r'\s*<?https?://(www\.)?github\.com/\S*');
  static final _blankRuns = RegExp(r'\n{3,}');

  String call(String notes) {
    final kept = <String>[];
    for (final line in notes.split('\n')) {
      final lower = line.toLowerCase();
      if (_hiddenWords.any(lower.contains)) continue;
      if (lower.contains('made their first contribution')) continue;
      final trimmed = line.trim();
      if (trimmed == '## New Contributors' ||
          trimmed.startsWith('**Full Changelog**')) {
        continue;
      }
      final clean = line
          .replaceAll(_author, '')
          .replaceAll(_githubLink, '')
          .trimRight();
      // A line that was only a link is gone, not left as an empty bullet.
      if (clean.trim().isEmpty && trimmed.isNotEmpty) continue;
      kept.add(clean);
    }
    return _withoutEmptyHeadings(
      kept,
    ).join('\n').replaceAll(_blankRuns, '\n\n').trim();
  }

  /// A heading whose lines were all left out goes too, so a release with
  /// nothing left says nothing rather than "What's Changed" over no list.
  static List<String> _withoutEmptyHeadings(List<String> lines) {
    final out = <String>[];
    for (final (i, line) in lines.indexed) {
      if (line.trimLeft().startsWith('#')) {
        final next = lines
            .skip(i + 1)
            .firstWhere((l) => l.trim().isNotEmpty, orElse: () => '');
        if (next.isEmpty || next.trimLeft().startsWith('#')) continue;
      }
      out.add(line);
    }
    return out;
  }
}

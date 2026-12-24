import '../value_objects/ticket_reference.dart';

/// Turns the tickets named in a Markdown message ("Bug 1092") into links to
/// [target], so they open like any other link. Code, addresses and existing
/// links are left as written.
class LinkTicketReferences {
  const LinkTicketReferences();

  static final _reference = RegExp(ticketReferencePattern);

  /// What to pass over, longest first, then a reference.
  static final _tokens = RegExp(
    r'```[\s\S]*?(?:```|$)'
    r'|(?<tick>`+)[\s\S]*?\k<tick>'
    r'|!?\[(?:[^\[\]]|\[[^\[\]]*\])*\]\([^)\s]*(?:\s[^)]*)?\)'
    r'|<[^>\s]+>'
    r'|https?://\S+'
    '|$ticketReferencePattern',
  );

  static final _target = RegExp(r'^@(bug|task|story)#(\d+)$');

  String call(String markdown) {
    // Most messages name no ticket; they skip the costlier scan.
    if (!_reference.hasMatch(markdown)) return markdown;
    return markdown.replaceAllMapped(_tokens, (m) {
      final ticket = ticketReferenceOf(m as RegExpMatch);
      return ticket == null ? m[0]! : '[${m[0]}](${target(ticket)})';
    });
  }

  /// The link a reference gets: not an address, as the message names no
  /// server; [parse] reads it back.
  static String target(TicketReference ticket) =>
      '@${ticket.type}#${ticket.id}';

  static TicketReference? parse(String link) {
    final m = _target.firstMatch(link.trim());
    return m == null ? null : (type: m[1]!, id: m[2]!);
  }
}

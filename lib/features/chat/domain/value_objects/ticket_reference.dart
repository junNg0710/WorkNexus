/// A ZenTao ticket named in running text: "Bug 1092", "task #11548".
typedef TicketReference = ({String type, String id});

/// Finds a [TicketReference] in text: the type and the number stand together,
/// optionally with `#` or `-` between them. One or two digits are left alone
/// ("bug 1, bug 2" counts things), as is a number that goes on as another one
/// (`bug 1092.5`) or a word that only ends in the type (`debug 1092`).
///
/// The groups are named so the pattern can be one alternative of a larger one.
const ticketReferencePattern =
    r'(?<![\w/#-])'
    '(?<ticketType>[Bb][Uu][Gg]|[Tt][Aa][Ss][Kk]|[Ss][Tt][Oo][Rr][Yy])'
    r'(?:[  ]?#[  ]?|[  -])'
    r'(?<ticketId>\d{3,7})'
    r'(?![\w/-]|[.,]\d)';

/// The ticket [match] names, when it matched by [ticketReferencePattern].
TicketReference? ticketReferenceOf(RegExpMatch match) {
  final type = match.namedGroup('ticketType');
  final id = match.namedGroup('ticketId');
  return type == null || id == null ? null : (type: type.toLowerCase(), id: id);
}

import '../../../../core/domain/value_objects/provider_type.dart';
import 'find_linked_ticket.dart';
import 'parse_merge_request_link.dart';

/// Pure use case: what a link to a ticket names — the same for every spelling
/// of a link to one ticket — or null when it is not a ticket's.
class IdentifyLinkedTicket {
  const IdentifyLinkedTicket();

  String? call(String url) {
    if (FindLinkedTicket.parse(url) case final t?) {
      return '${t.host}/${t.type.toLowerCase()}/${t.id}';
    }
    final link = const ParseMergeRequestLink()(url);
    if (link == null) return null;
    // GitHub numbers issues and pull requests together, so either address
    // leads to the same item (see `ParseMergeRequestLink.same`).
    final kind = link.provider == ProviderType.github ? '' : link.kind.name;
    return '${link.host}/${link.project.toLowerCase()}/$kind/${link.number}';
  }
}

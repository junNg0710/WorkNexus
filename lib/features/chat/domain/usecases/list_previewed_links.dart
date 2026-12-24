import '../entities/chat_message.dart';
import 'identify_linked_ticket.dart';
import 'list_message_links.dart';

/// What stands under a message for the links in it, top to bottom: the bugs,
/// tasks and merge requests ([flows]), the stories and issues ([items]), the
/// CI [jobs], then one web [page].
typedef PreviewedLinks = ({
  List<String> flows,
  List<String> items,
  List<String> jobs,
  String? page,
});

extension PreviewedLinksCount on PreviewedLinks {
  bool get isEmpty =>
      flows.isEmpty && items.isEmpty && jobs.isEmpty && page == null;
  bool get isNotEmpty => !isEmpty;
}

/// Picks the links of a message that get a preview under it: each ticket once
/// however often it is linked, a few stories and issues at most, and the
/// first other page.
class ListPreviewedLinks {
  const ListPreviewedLinks();

  /// Each of them is a card of its own, so a long list of links does not fill
  /// the chat with them.
  static const int maxItems = 4;

  /// Builds are big cards: the first few of those linked.
  static const int maxJobs = 2;

  PreviewedLinks call(ChatMessage message) {
    final links = const ListMessageLinks()(message);
    final flows = ListMessageLinks.flowsOf(links);
    // GitHub opens a pull request under the address of an issue too.
    final seen = {for (final url in flows) ?const IdentifyLinkedTicket()(url)};
    return (
      flows: flows,
      items: [
        for (final url in links.tickets)
          if (!ListMessageLinks.hasFlow(url) &&
              seen.add(const IdentifyLinkedTicket()(url) ?? url))
            url,
      ].take(maxItems).toList(),
      jobs: links.jobs.take(maxJobs).toList(),
      page: links.pages.firstOrNull,
    );
  }
}

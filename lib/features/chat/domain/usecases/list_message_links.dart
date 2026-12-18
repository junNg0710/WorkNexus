import '../../../../core/domain/value_objects/ci_job_link.dart';
import '../../../../core/domain/value_objects/linked_item_kind.dart';
import '../entities/chat_message.dart';
import '../value_objects/message_content.dart';
import '../value_objects/web_links.dart';
import 'find_linked_ticket.dart';
import 'identify_linked_ticket.dart';
import 'parse_merge_request_link.dart';

/// The web addresses a message carries: those that name a ticket (a ZenTao
/// bug, task or story, a merge request, an issue), CI [jobs], and the other
/// pages.
typedef MessageLinks = ({
  List<String> tickets,
  List<String> jobs,
  List<String> pages,
});

/// Splits a message's links into tickets and CI jobs, shown as live cards,
/// and ordinary web pages, which get a preview.
class ListMessageLinks {
  const ListMessageLinks();

  MessageLinks call(ChatMessage message) {
    final urls = switch (message.content) {
      _ when message.deleted => const <String>[],
      TextContent(:final text) => chatUrls(text),
      LinkContent(:final url) => [url],
      _ => const <String>[],
    };
    if (urls.isEmpty) {
      return (tickets: const [], jobs: const [], pages: const []);
    }
    // One card for a job however it is linked (its log, its artifacts).
    final seen = <String>{};
    return (
      tickets: urls.where(isTicketLink).toList(),
      jobs: [
        for (final url in urls)
          if (parseCiJobLink(url) case final job?
              when !isTicketLink(url) && seen.add('${job.host}/${job.id}'))
            url,
      ],
      pages: urls
          .where((u) => !isTicketLink(u) && parseCiJobLink(u) == null)
          .toList(),
    );
  }

  /// Whether [url] names something that moves through stages — a bug, a task
  /// or a merge request — rather than a story or an issue.
  static bool hasFlow(String url) =>
      const {'bug', 'task'}.contains(FindLinkedTicket.parse(url)?.type) ||
      const ParseMergeRequestLink()(url)?.kind == LinkedItemKind.mergeRequest;

  /// The links of [message] that do ([hasFlow]), one for each ticket however
  /// often and under whatever address it is linked.
  List<String> flows(ChatMessage message) => flowsOf(call(message));

  /// [flows], of links already listed.
  static List<String> flowsOf(MessageLinks links) {
    final seen = <String>{};
    return [
      for (final url in links.tickets)
        if (hasFlow(url) && seen.add(const IdentifyLinkedTicket()(url) ?? url))
          url,
    ];
  }

  static bool isTicketLink(String url) =>
      const ParseMergeRequestLink()(url) != null ||
      FindLinkedTicket.parse(url) != null;
}

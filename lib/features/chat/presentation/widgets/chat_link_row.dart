import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/util/labels.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../core/widgets/ticket_kind_icon.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/usecases/list_chat_links.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_work_providers.dart';
import 'chat_labels.dart';
import 'chat_link_thumb.dart';
import 'chat_links.dart';
import 'chat_sent_line.dart';
import 'chat_snack.dart';
import 'chat_view_in_chat_button.dart';
import 'ci_job_labels.dart';
import 'ticket_flow_labels.dart';

/// One link sent in a chat: what its page shows and is called (its address
/// until that is known), the site, who sent it and when. A tap opens it as it
/// does in a message. A story or an issue names itself and its state.
class ChatLinkRow extends ConsumerWidget {
  const ChatLinkRow({
    super.key,
    required this.link,
    required this.users,
    required this.onView,
  });

  final ChatSharedLink link;
  final Map<int, ChatUser> users;

  /// Goes to the message it was sent in; null when there is none to go to.
  final VoidCallback? onView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.spacing;
    final l = AppL10n.of(context);
    final url = link.url;
    final ticket = link.isTicket
        ? ref.watch(chatLinkedTicketProvider(url)).ticket
        : null;
    // A build's page says nothing of the build: its card's data does.
    final ciJob = !link.isTicket && isCiJobLink(url);
    final job = ciJob ? watchCiJob(ref, url) : null;
    final preview = link.isTicket || ciJob
        ? null
        : ref.watch(chatLinkPreviewProvider(url)).value;
    return Row(
      children: [
        Expanded(
          child: Tooltip(
            message: url,
            excludeFromSemantics: true,
            child: InkWell(
              mouseCursor: WidgetStateMouseCursor.clickable,
              borderRadius: BorderRadius.circular(context.radii.card),
              onTap: () => openChatLink(ref, url),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: s.md),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: s.lg,
                  children: [
                    ChatLinkThumb(
                      url: url,
                      imageUrl: preview?.imageUrl,
                      icon: link.isTicket
                          ? ticketKindGlyph(ticketKind(url))
                          : ciJob
                          ? LucideIcons.package300
                          : null,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ticket?.title ??
                                (job == null ? null : ciJobTitle(l, job)) ??
                                preview?.title ??
                                _bare(url),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.typography.bodyStrong.copyWith(
                              color: context.colors.textPrimary,
                            ),
                          ),
                          Text(
                            link.isTicket
                                ? [
                                    ticketReference(url),
                                    if (ticket != null)
                                      statusLabel(l, ticket.status),
                                  ].join(', ')
                                : job != null && job.action.isNotEmpty
                                ? job.action
                                : chatLinkSite(url),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.typography.bodySm.copyWith(
                              color: context.chatColors.ink,
                            ),
                          ),
                          ChatSentLine(
                            users: users,
                            senderId: link.senderId,
                            at: link.at,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        SizedBox(width: s.xs),
        if (onView case final view?) ChatViewInChatButton(onTap: view),
        AppIconButton(
          size: AppIconButtonSize.small,
          icon: LucideIcons.copy300,
          tooltip: l.copyLink,
          onPressed: () {
            Clipboard.setData(ClipboardData(text: url));
            showChatSnack(context, l.chatLinkCopied);
          },
        ),
      ],
    );
  }

  static String _bare(String url) => url.replaceFirst(RegExp('^https?://'), '');
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/settings/app_settings.dart';
import '../../../../core/settings/link_preview_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/chat_style_palette.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/usecases/list_previewed_links.dart';
import '../providers/chat_providers.dart';
import 'chat_style.dart';
import 'ci_job_card.dart';
import 'item_preview_card.dart';
import 'link_preview_card.dart';
import 'mini_previews.dart';
import 'preview_frame.dart';
import 'preview_ink.dart';
import 'ticket_flow_list.dart';
import 'ticket_preview_card.dart';

/// What goes under [message] for its links: nothing while the Link previews
/// setting is off, so no page is read for them either.
PreviewedLinks watchPreviewedLinks(WidgetRef ref, ChatMessage message) =>
    ref.watch(appSettingsProvider.select((s) => s.chatLinkPreviews)) ==
        LinkPreviewMode.off
    ? (flows: const [], items: const [], jobs: const [], page: null)
    : const ListPreviewedLinks()(message);

/// Under a message's bubble, the same in every chat style: what it [links],
/// a card for each kind (see [ListPreviewedLinks]), or with the Link previews
/// setting at Minimal one frame of short rows. They hang on the bubble, and
/// on each other, by a short line at the message's own side, so they read as
/// part of that message and not as ones of their own.
class MessagePreviews extends ConsumerWidget {
  const MessagePreviews({
    super.key,
    required this.thread,
    required this.message,
    required this.links,
    required this.style,
    required this.alignEnd,
    this.gutter = EdgeInsets.zero,
    this.onWallpaper = true,
  });

  final ChatThreadKey thread;
  final ChatMessage message;
  final PreviewedLinks links;
  final ChatStyle style;

  /// Own messages (right side) have theirs at the right.
  final bool alignEnd;

  /// What the style keeps beside the bubble for its tail.
  final EdgeInsets gutter;

  /// False in a thread's panel, which has no wallpaper under it.
  final bool onWallpaper;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sizes = context.sizes;
    final c = context.colors;
    final (:flows, :items, :jobs, :page) = links;
    final minimal =
        ref.watch(appSettingsProvider.select((s) => s.chatLinkPreviews)) ==
        LinkPreviewMode.minimal;
    final cards = minimal
        ? [MiniPreviews(links: links, thread: thread, storageId: message.gid)]
        : [
            if (flows.length == 1)
              TicketPreviewCard(url: flows.single, thread: thread)
            else if (flows.isNotEmpty)
              TicketFlowList(
                urls: flows,
                thread: thread,
                storageId: message.gid,
              ),
            for (final url in items)
              ItemPreviewCard(
                key: ValueKey(url),
                url: url,
                accountId: thread.accountId,
              ),
            for (final url in jobs) CiJobCard(key: ValueKey(url), url: url),
            if (page != null) LinkPreviewCard(url: page),
          ];
    final quiet = onWallpaper
        ? ChatStylePalette.metaOn(c, style.backdrop)
        : c.textSecondary;
    final connector = _Connector(
      color: quiet.withValues(alpha: 0.62),
      alignEnd: alignEnd,
    );
    return PreviewInkScope(
      ink: PreviewInk.forStyle(context, style),
      child: Padding(
        padding: gutter,
        child: ConstrainedBox(
          // One width for all of them, as one card hangs on the other.
          constraints: BoxConstraints(
            maxWidth: minimal || flows.length > 1
                ? sizes.ticketList
                : sizes.ticketCard,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, card) in cards.indexed) ...[
                connector,
                PreviewFrame(last: i == cards.length - 1, child: card),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// What to keep free under [message], on top of the [gap] there is in a run,
/// before its sender's next one, which would look like one more of the cards
/// that hang on it: no more than [most], the space between senders.
double spaceAfterPreviews(
  BuildContext context,
  WidgetRef ref,
  ChatMessage message, {
  required double gap,
  required double most,
}) => watchPreviewedLinks(ref, message).isEmpty
    ? 0
    : math.max(0, math.min(context.spacing.xl, most) - gap);

/// The gap over a card and the line across it.
class _Connector extends StatelessWidget {
  const _Connector({required this.color, required this.alignEnd});

  final Color color;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) => Container(
    height: context.sizes.previewGap,
    padding: EdgeInsets.symmetric(horizontal: context.spacing.xl4),
    alignment: alignEnd ? Alignment.centerRight : Alignment.centerLeft,
    child: ColoredBox(
      color: color,
      child: SizedBox(
        width: context.sizes.previewConnector,
        height: double.infinity,
      ),
    ),
  );
}

import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/list_previewed_links.dart';
import '../providers/chat_providers.dart';
import 'mini_link_rows.dart';
import 'mini_ticket_rows.dart';
import 'preview_ink.dart';
import 'ticket_flow_list.dart';

/// What a message [links], as the short previews show them: one frame, a
/// row of two lines for each link, a hairline between rows. Tickets past the
/// first few wait for "Show N more", as in the list of them.
class MiniPreviews extends StatefulWidget {
  const MiniPreviews({
    super.key,
    required this.links,
    required this.thread,
    required this.storageId,
  });

  final PreviewedLinks links;
  final ChatThreadKey thread;

  /// Names the message, so its tickets are still all shown when scrolled
  /// back to.
  final String storageId;

  @override
  State<MiniPreviews> createState() => _MiniPreviewsState();
}

class _MiniPreviewsState extends State<MiniPreviews> {
  late final Object _slot = (MiniPreviews, widget.storageId);
  late bool _all =
      PageStorage.maybeOf(context)?.readState(context, identifier: _slot) ==
      true;

  void _flip() {
    setState(() => _all = !_all);
    PageStorage.maybeOf(context)?.writeState(context, _all, identifier: _slot);
  }

  @override
  Widget build(BuildContext context) {
    final (:flows, :items, :jobs, :page) = widget.links;
    final thread = widget.thread;
    final hidden = flows.length - kTicketsShownFirst;
    final rows = [
      for (final url in _all ? flows : flows.take(kTicketsShownFirst))
        MiniTicketRow(key: ValueKey(url), url: url, thread: thread),
      if (hidden > 0) _ShowMore(all: _all, hidden: hidden, onTap: _flip),
      for (final url in items)
        MiniItemRow(key: ValueKey(url), url: url, accountId: thread.accountId),
      for (final url in jobs) MiniCiRow(key: ValueKey(url), url: url),
      if (page != null) MiniPageRow(key: ValueKey(page), url: page),
    ];
    final divider = BoxDecoration(
      border: Border(top: BorderSide(color: PreviewInk.of(context).line)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, row) in rows.indexed)
          DecoratedBox(
            decoration: i == 0 ? const BoxDecoration() : divider,
            child: row,
          ),
      ],
    );
  }
}

class _ShowMore extends StatelessWidget {
  const _ShowMore({
    required this.all,
    required this.hidden,
    required this.onTap,
  });

  final bool all;
  final int hidden;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final s = context.spacing;
    return HoverSurface(
      onTap: onTap,
      alignment: Alignment.center,
      padding: EdgeInsets.symmetric(horizontal: s.xl, vertical: s.md),
      child: Text(
        all ? l.chatTicketsShowLess : l.chatTicketsShowMore(hidden),
        style: context.typography.bodySm.copyWith(
          color: PreviewInk.of(context).actionInk,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

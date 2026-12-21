import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/chat_providers.dart';
import 'preview_frame.dart';
import 'preview_ink.dart';
import 'ticket_flow_row.dart';

/// Tickets shown before "Show N more": a row may have to be fetched, so the
/// others are only built when asked for.
const int kTicketsShownFirst = 4;

/// Narrower than this a row does not say who has the ticket.
const double _kPersonWidth = 320;

/// The tickets one message links, when there are several: how many, then a row
/// for each, the first few until the others are asked for.
class TicketFlowList extends StatefulWidget {
  const TicketFlowList({
    super.key,
    required this.urls,
    required this.thread,
    required this.storageId,
  });

  final List<String> urls;
  final ChatThreadKey thread;

  /// Names the message, so the list is still open when scrolled back to.
  final String storageId;

  @override
  State<TicketFlowList> createState() => _TicketFlowListState();
}

class _TicketFlowListState extends State<TicketFlowList> {
  late final Object _slot = (TicketFlowList, widget.storageId);
  late bool _all =
      PageStorage.maybeOf(context)?.readState(context, identifier: _slot) ==
      true;

  void _flip() {
    setState(() => _all = !_all);
    PageStorage.maybeOf(context)?.writeState(context, _all, identifier: _slot);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final s = context.spacing;
    final ink = PreviewInk.of(context);
    final divider = BoxDecoration(
      border: Border(top: BorderSide(color: ink.line)),
    );
    final urls = widget.urls;
    final hidden = urls.length - kTicketsShownFirst;
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          PreviewHeader(name: l.chatTicketsCount(urls.length)),
          for (final (i, url)
              in (_all ? urls : urls.take(kTicketsShownFirst)).indexed)
            DecoratedBox(
              key: ValueKey(url),
              decoration: i == 0 ? const BoxDecoration() : divider,
              child: TicketFlowRow(
                url: url,
                thread: widget.thread,
                showPerson: constraints.maxWidth > _kPersonWidth,
              ),
            ),
          if (hidden > 0)
            DecoratedBox(
              decoration: divider,
              child: HoverSurface(
                onTap: _flip,
                alignment: Alignment.center,
                padding: EdgeInsets.symmetric(horizontal: s.xl, vertical: s.md),
                child: Text(
                  _all ? l.chatTicketsShowLess : l.chatTicketsShowMore(hidden),
                  style: context.typography.bodySm.copyWith(
                    color: ink.actionInk,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

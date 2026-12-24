import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../domain/usecases/group_by_period.dart';
import '../../domain/usecases/seek_older_shared.dart';
import '../providers/chat_providers.dart';
import 'chat_older_messages.dart';
import 'chat_side_panel_frame.dart';

/// Things from a chat's messages listed beside it: under when they were sent,
/// with more of them ([wanted]) looked for in older messages as the list is
/// scrolled to its end. Built as they scroll in, as a row may ask a server
/// for what it shows.
class ChatPeriodList<T> extends StatelessWidget {
  const ChatPeriodList({
    super.key,
    required this.thread,
    required this.wanted,
    required this.items,
    required this.at,
    required this.none,
    required this.rows,
    this.leading,
  });

  final ChatThreadKey thread;
  final ChatShared wanted;

  /// Newest first.
  final List<T> items;

  /// When one was sent.
  final DateTime Function(T item) at;

  /// Said in an empty list.
  final String none;

  /// What one period's items are drawn as: a row each, or a few to a row.
  final List<WidgetBuilder> Function(List<T> items) rows;

  /// Over everything else.
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final groups = const GroupByPeriod()(items, at, now: DateTime.now());
    final built = <WidgetBuilder>[
      if (leading case final leading?) (_) => leading,
      if (items.isEmpty) (_) => ChatPanelNote(none),
      for (final (i, (:period, :items)) in groups.indexed) ...[
        (context) => Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : s.md),
          child: ChatPanelHeading(
            chatPeriodLabel(context, period),
            quiet: true,
          ),
        ),
        ...rows(items),
      ],
      (_) => Padding(
        padding: EdgeInsets.only(top: s.md),
        child: ChatOlderFooter(
          thread: thread,
          wanted: wanted,
          listsAny: items.isNotEmpty,
        ),
      ),
    ];
    return ChatOlderOnScroll(
      thread: thread,
      wanted: wanted,
      child: ListView.builder(
        padding: chatPanelPadding(context),
        itemCount: built.length,
        itemBuilder: (context, i) => built[i](context),
      ),
    );
  }
}

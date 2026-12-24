import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/error/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/inline_status.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/group_by_period.dart';
import '../../domain/usecases/seek_older_shared.dart';
import '../providers/chat_older_providers.dart';
import '../providers/chat_providers.dart';
import 'chat_snack.dart';

/// How near its end a list starts loading older messages by itself.
const double _kNearEnd = 80;

/// "This week", "Earlier", "November": the heading over what is from then.
String chatPeriodLabel(BuildContext context, ChatPeriod period) {
  final l = AppL10n.of(context);
  final locale = Localizations.localeOf(context).toString();
  final month = period.start;
  return switch (period.kind) {
    ChatPeriodKind.thisWeek => l.chatPeriodThisWeek,
    ChatPeriodKind.lastWeek => l.chatPeriodLastWeek,
    ChatPeriodKind.earlier => l.chatPeriodEarlier,
    ChatPeriodKind.month when month.year == DateTime.now().year =>
      DateFormat.LLLL(locale).format(month),
    ChatPeriodKind.month => DateFormat.yMMMM(locale).format(month),
  };
}

Future<void> _seek(
  BuildContext context,
  WidgetRef ref,
  ChatThreadKey thread,
  ChatShared wanted,
) async {
  final result = await ref
      .read(chatOlderProvider(thread).notifier)
      .seek(wanted);
  if (result case Err(:final failure) when context.mounted) {
    showChatFailure(context, failure);
  }
}

/// A list beside the chat ([child]) that looks for older messages with more
/// of what it lists ([wanted]) as it is scrolled to its end.
class ChatOlderOnScroll extends ConsumerWidget {
  const ChatOlderOnScroll({
    super.key,
    required this.thread,
    required this.wanted,
    required this.child,
  });

  final ChatThreadKey thread;
  final ChatShared wanted;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      NotificationListener<ScrollUpdateNotification>(
        onNotification: (scroll) {
          final at = scroll.metrics;
          // After a failed try only the button tries again: scrolling on
          // would report the same failure over and over.
          if (at.pixels > 0 &&
              at.extentAfter < _kNearEnd &&
              ref.read(chatHasOlderProvider(thread)) &&
              !ref.read(chatOlderProvider(thread)).failed) {
            _seek(context, ref, thread, wanted);
          }
          return false;
        },
        child: child,
      );
}

/// The end of such a list: "Load older", how far back the search is, or that
/// the chat's start was reached ([listsAny]: not under an empty list).
class ChatOlderFooter extends ConsumerWidget {
  const ChatOlderFooter({
    super.key,
    required this.thread,
    required this.wanted,
    required this.listsAny,
  });

  final ChatThreadKey thread;
  final ChatShared wanted;
  final bool listsAny;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final quiet = context.typography.secondary.copyWith(
      color: context.colors.textSecondary,
    );
    final Widget child;
    if (ref.watch(chatOlderProvider(thread).select((s) => s.seeking))) {
      final back = ref
          .watch(chatTimelineExtentProvider(thread))
          .value
          ?.oldestSentAt;
      final locale = Localizations.localeOf(context).toString();
      child = Row(
        mainAxisSize: MainAxisSize.min,
        spacing: context.spacing.md,
        children: [
          const AppInlineSpinner(),
          Flexible(
            child: Text(
              back == null
                  ? l.chatSeekingOlder
                  : l.chatSeekingOlderTo(DateFormat.MMMd(locale).format(back)),
              style: quiet,
            ),
          ),
        ],
      );
    } else if (ref.watch(chatHasOlderProvider(thread))) {
      child = AppButton.outlinedNeutral(
        size: AppButtonSize.small,
        onPressed: () => _seek(context, ref, thread, wanted),
        child: Text(l.chatLoadOlderShort),
      );
    } else if (listsAny) {
      child = Text(
        l.chatNothingOlder,
        textAlign: TextAlign.center,
        style: quiet,
      );
    } else {
      return const SizedBox.shrink();
    }
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: context.sizes.controlLg),
      child: Center(child: child),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../providers/chat_ai_providers.dart';
import '../providers/chat_providers.dart';
import 'chat_catch_up_chip.dart';
import 'message_room.dart';

/// How wide the chat must be for a summary to be offered at all: the chat's
/// name comes first.
const double _kSummaryRoom = 420;

/// In the chat's header: an offer to summarize what came in while away, when
/// there is enough of it. [room] is the chat's width.
class ChatHeaderOffers extends ConsumerWidget {
  const ChatHeaderOffers({super.key, required this.thread, required this.room});

  final ChatThreadKey thread;
  final double room;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    // Watched for as long as the chat is open, so the names are loaded by
    // the time a summary starts.
    ref.watch(chatAiPeopleProvider(thread.accountId));
    if (!ref.watch(chatOffersCatchUpProvider(thread)) || room < _kSummaryRoom) {
      return const SizedBox.shrink();
    }
    return ChatCatchUpChip(
      thread: thread,
      label: room >= kChatWideRoom
          ? l.chatSummarizeNew(ref.watch(chatUnreadOnOpenProvider(thread)))
          : room >= kChatWordsRoom
          ? l.chatAiCatchUpAction
          : null,
    );
  }
}

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/chat_message.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_search_providers.dart';
import 'chat_layout.dart';
import 'chat_panels.dart';

/// Starts searching chat [chat], its results in the side panel's place; or
/// ends the search going on there.
void toggleChatSearch(BuildContext context, WidgetRef ref, ChatThreadKey chat) {
  if (ref.read(chatThreadSearchProvider(chat)).isOpen) {
    return closeChatSearch(context, ref, chat);
  }
  _openChatSearch(ref, chat);
}

void _openChatSearch(WidgetRef ref, ChatThreadKey chat) {
  final thread = ref.read(openReplyThreadProvider(chat).notifier);
  ref
      .read(chatThreadSearchProvider(chat).notifier)
      .open(replyThread: thread.state);
  // The results would be under it.
  thread.state = null;
}

/// ⌘/Ctrl+F in the chat of [accountId]: the caret goes to the open chat's
/// search, opening it (or bringing its results back) first; with no chat
/// open, to the chat list's search.
void findInChat(WidgetRef ref, String accountId) {
  final request = ref.read(chatFindRequestProvider.notifier);
  final gid = ref.read(selectedChatGidProvider(accountId));
  if (gid == null) {
    request.state = (inChat: false, press: request.state.press + 1);
    return;
  }
  final chat = (accountId: accountId, chatGid: gid);
  final search = ref.read(chatThreadSearchProvider(chat));
  // Opening, the search takes the caret by itself.
  if (!search.isOpen) return _openChatSearch(ref, chat);
  if (search.isListAway) {
    ref.read(chatThreadSearchProvider(chat).notifier).showList(shown: true);
  }
  request.state = (inChat: true, press: request.state.press + 1);
}

/// Ends the search of chat [chat]: beside it is what was there before. With
/// no room there, that would lie over the chat the user goes back to, so
/// nothing does.
void closeChatSearch(BuildContext context, WidgetRef ref, ChatThreadKey chat) {
  final search = ref.read(chatThreadSearchProvider(chat));
  if (!search.isOpen) return;
  ref.read(chatThreadSearchProvider(chat).notifier).close();
  if (!ChatLayoutScope.of(context).infoRoom) {
    return closeChatSidePanel(ref, chat);
  }
  final thread = ref.read(openReplyThreadProvider(chat).notifier);
  thread.state ??= search.replyThread;
}

/// Uncovers chat [chat], which the results of its search lie over: they can
/// be brought back, unless nothing was searched for yet.
void putSearchAway(BuildContext context, WidgetRef ref, ChatThreadKey chat) {
  if (!ref.read(chatThreadSearchProvider(chat)).isSearching) {
    return closeChatSearch(context, ref, chat);
  }
  ref.read(chatThreadSearchProvider(chat).notifier).showList(shown: false);
}

/// Goes to [result] in chat [chat]. Over the messages, the results would
/// hide it: they make way.
void openSearchResult(
  BuildContext context,
  WidgetRef ref,
  ChatThreadKey chat,
  ChatMessage result,
) {
  final search = ref.read(chatThreadSearchProvider(chat).notifier)
    ..pick(result);
  if (!ChatLayoutScope.of(context).infoRoom) search.showList(shown: false);
  _goTo(ref, chat, result);
}

/// Goes to the result [by] places older than the one gone to last, or newer
/// (negative). Unlike a click on one, it leaves the results where they are,
/// also over the chat: the user is going through them.
Future<void> stepSearch(WidgetRef ref, ChatThreadKey chat, int by) async {
  final result = await ref.read(chatSearchStepsProvider(chat)).step(by);
  if (result != null && ref.context.mounted) _goTo(ref, chat, result);
}

void _goTo(WidgetRef ref, ChatThreadKey chat, ChatMessage result) {
  if (result.serverId case final id?) jumpToChatMessage(ref, chat, id);
}

/// The keys of a search around [child]: Enter and arrow down go to an older
/// result, Shift+Enter and arrow up to a newer one, Esc ends it.
class ChatSearchKeys extends ConsumerWidget {
  const ChatSearchKeys({
    super.key,
    required this.thread,
    this.field,
    this.focusNode,
    required this.child,
  });

  final ChatThreadKey thread;

  /// What the user types in, if anything: while an input method is putting a
  /// word together there, the keys are its own.
  final TextEditingController? field;

  /// For the keys to work with no field to type in.
  final FocusNode? focusNode;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Focus(
    focusNode: focusNode,
    // Only when nothing else has it.
    autofocus: focusNode != null,
    canRequestFocus: field == null,
    skipTraversal: true,
    onKeyEvent: (_, event) {
      if (event is KeyUpEvent) return KeyEventResult.ignored;
      // On a button, Enter presses it.
      if (!(focusNode?.hasPrimaryFocus ?? true) &&
          (event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.numpadEnter)) {
        return KeyEventResult.ignored;
      }
      if (field?.value.composing case final word?
          when word.isValid && !word.isCollapsed) {
        return KeyEventResult.ignored;
      }
      final by = switch (event.logicalKey) {
        LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter =>
          HardwareKeyboard.instance.isShiftPressed ? -1 : 1,
        LogicalKeyboardKey.arrowDown => 1,
        LogicalKeyboardKey.arrowUp => -1,
        LogicalKeyboardKey.escape => 0,
        _ => null,
      };
      if (by == null) return KeyEventResult.ignored;
      if (by == 0) {
        closeChatSearch(context, ref, thread);
      } else {
        stepSearch(ref, thread, by);
      }
      return KeyEventResult.handled;
    },
    child: child,
  );
}

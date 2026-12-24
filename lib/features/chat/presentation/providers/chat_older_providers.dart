import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/result.dart';
import '../../domain/usecases/seek_older_shared.dart';
import '../../domain/value_objects/chat_timeline_extent.dart';
import 'chat_providers.dart';

/// How far back the stored messages of a chat go; null when it cannot be
/// read. Read again as older ones are shown or stored.
final chatTimelineExtentProvider = FutureProvider.autoDispose
    .family<ChatTimelineExtent?, ChatThreadKey>((ref, thread) async {
      ref.watch(
        chatMessagesProvider(
          thread,
        ).select((shown) => shown.value?.firstOrNull?.gid),
      );
      final extent = await ref
          .watch(chatRepositoryProvider)
          .timelineExtent(thread.accountId, thread.chatGid);
      return extent.valueOrNull;
    });

/// Looking for older work and files: whether it is under way, whether the
/// server said there is nothing older, and whether the last try failed.
typedef ChatOlderState = ({bool seeking, bool atStart, bool failed});

/// Stores older messages of a chat for the lists beside it, which all read
/// from them: one search at a time.
class ChatOlderController extends Notifier<ChatOlderState> {
  ChatOlderController(this.thread);

  final ChatThreadKey thread;

  @override
  ChatOlderState build() => (seeking: false, atStart: false, failed: false);

  /// Looks back until something [wanted] turns up; see [SeekOlderShared].
  Future<Result<void>> seek(ChatShared wanted) async {
    if (state.seeking || state.atStart) return const Ok(null);
    state = (seeking: true, atStart: false, failed: false);
    final result = await SeekOlderShared(ref.read(chatRepositoryProvider))(
      thread.accountId,
      thread.chatGid,
      wanted,
      onPage: _reread,
    );
    if (ref.mounted) {
      state = (
        seeking: false,
        atStart: result.valueOrNull ?? false,
        failed: result is Err,
      );
      _reread();
    }
    return result;
  }

  /// Reads how far back it goes now; false once the chat is closed, which
  /// ends the search.
  bool _reread() {
    if (!ref.mounted) return false;
    ref.invalidate(chatTimelineExtentProvider(thread));
    return true;
  }
}

final chatOlderProvider = NotifierProvider.autoDispose
    .family<ChatOlderController, ChatOlderState, ChatThreadKey>(
      ChatOlderController.new,
    );

/// Whether the chat has messages older than those stored, so that counts of
/// what they hold may still grow. Not while that is unknown.
final chatHasOlderProvider = Provider.autoDispose.family<bool, ChatThreadKey>(
  (ref, thread) =>
      !ref.watch(chatOlderProvider(thread).select((s) => s.atStart)) &&
      !(ref.watch(chatTimelineExtentProvider(thread)).value?.reachesStart ??
          true),
);

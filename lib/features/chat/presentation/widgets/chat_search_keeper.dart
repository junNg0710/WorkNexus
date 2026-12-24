import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/chat_history_download.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_search_providers.dart';

/// In the tree for as long as a chat is searched, drawing nothing: keeps what
/// was found while the results are out of sight, and downloads what the
/// search cannot see. It only sees messages stored on this device, so while
/// those do not yet go back as far as the search period the rest is fetched,
/// at once and without asking (the results show how far it is).
class ChatSearchKeeper extends ConsumerWidget {
  const ChatSearchKeeper({super.key, required this.thread});

  final ChatThreadKey thread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(chatThreadSearchMatchesProvider(thread), (_, _) {});
    final searching = ref.watch(
      chatThreadSearchProvider(thread).select((s) => s.isSearching),
    );
    final idle =
        ref.watch(chatHistoryDownloadProvider(thread)) is ChatHistoryIdle;
    // Only once known, and not the previous answer while another period is
    // checked: unknown is not a reason to ask the server.
    final complete = ref.watch(chatHistoryCompleteProvider(thread));
    if (idle && searching && !complete.isLoading && complete.value == false) {
      // Not during build: starting changes provider state.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          ref.read(chatHistoryDownloadProvider(thread).notifier).start();
        }
      });
    }
    return const SizedBox.shrink();
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../../core/error/result.dart';
import '../../../../core/util/fold_text.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/usecases/step_search_result.dart';
import '../../domain/value_objects/chat_search_period.dart';
import 'chat_providers.dart';

part 'chat_search_providers.freezed.dart';

/// How many search results one page brings; asking for more, or stepping
/// past the last one, brings another page.
const chatSearchPageSize = 100;

/// The results loaded so far, newest first, and whether more are stored.
typedef ChatSearchResults = ({List<ChatMessage> messages, bool hasMore});

const _noResults = (messages: <ChatMessage>[], hasMore: false);

/// The last ⌘/Ctrl+F in the chat: whether it sent the caret to the open
/// chat's search ([inChat]) or to the chat list's. [press] counts the
/// presses, so pressing again with the caret elsewhere still moves it.
final chatFindRequestProvider = StateProvider<({bool inChat, int press})>(
  (ref) => (inChat: false, press: 0),
);

/// How far back searches of an account look, in whichever chat.
final chatSearchPeriodProvider = StateProvider.family<ChatSearchPeriod, String>(
  (ref, accountId) => ChatSearchPeriod.all,
);

/// A search in one chat.
@freezed
abstract class ChatThreadSearch with _$ChatThreadSearch {
  const factory ChatThreadSearch({
    @Default(false) bool isOpen,

    /// The results step aside while the search goes on: they lie over the
    /// message just gone to, or the user hid the panel they are in.
    @Default(false) bool isListAway,
    @Default('') String query,

    /// The gid of the result gone to last: results come in while older
    /// messages download, so its place among them is no name for it.
    String? picked,

    /// How many results to load.
    @Default(chatSearchPageSize) int limit,

    /// The reply thread the results took the place of.
    int? replyThread,
  }) = _ChatThreadSearch;

  const ChatThreadSearch._();

  bool get isSearching => isOpen && query.trim().isNotEmpty;

  /// Whether the results take the side panel's place.
  bool get showsList => isOpen && !isListAway;
}

final chatThreadSearchProvider =
    NotifierProvider.family<
      ChatThreadSearchController,
      ChatThreadSearch,
      ChatThreadKey
    >(ChatThreadSearchController.new);

class ChatThreadSearchController extends Notifier<ChatThreadSearch> {
  ChatThreadSearchController(this.thread);

  final ChatThreadKey thread;

  @override
  ChatThreadSearch build() {
    // Another period finds other messages: one page of them again.
    ref.listen(
      chatSearchPeriodProvider(thread.accountId),
      (_, _) => state = state.copyWith(limit: chatSearchPageSize),
    );
    return const ChatThreadSearch();
  }

  /// Starts a search, in the place of [replyThread] when one is open.
  void open({int? replyThread}) =>
      state = ChatThreadSearch(isOpen: true, replyThread: replyThread);

  void close() => state = const ChatThreadSearch();

  void search(String query) {
    if (query == state.query) return;
    state = state.copyWith(
      query: query,
      picked: null,
      limit: chatSearchPageSize,
    );
  }

  void pick(ChatMessage result) => state = state.copyWith(picked: result.gid);

  void showList({required bool shown}) =>
      state = state.copyWith(isListAway: !shown);

  void loadMore() =>
      state = state.copyWith(limit: state.limit + chatSearchPageSize);
}

/// What the search of a chat looks for in a message's text as it is written
/// (see [FoldText.matcher]); null while nothing is searched.
final chatSearchWordsProvider = Provider.autoDispose
    .family<RegExp?, ChatThreadKey>(
      (ref, key) => const FoldText().matcher(
        ref.watch(
          chatThreadSearchProvider(key).select((s) => s.isOpen ? s.query : ''),
        ),
      ),
    );

/// The messages found in a chat.
final chatThreadSearchMatchesProvider = FutureProvider.autoDispose
    .family<ChatSearchResults, ChatThreadKey>((ref, key) {
      final (query, limit) = ref.watch(
        chatThreadSearchProvider(key).select((s) => (s.query, s.limit)),
      );
      return _search(ref, key.accountId, key.chatGid, query, limit);
    });

/// Steps through what a search of a chat found. Apart from
/// [ChatThreadSearchController]: what is found depends on that one.
final chatSearchStepsProvider = Provider.family<ChatSearchSteps, ChatThreadKey>(
  ChatSearchSteps.new,
);

class ChatSearchSteps {
  const ChatSearchSteps(this._ref, this._thread);

  final Ref _ref;
  final ChatThreadKey _thread;

  /// Picks the result [by] places from the one picked (see
  /// [StepSearchResult]), loading the page it is on first if need be. Null
  /// when there is none to go to.
  Future<ChatMessage?> step(int by) async {
    final matches = chatThreadSearchMatchesProvider(_thread);
    final search = chatThreadSearchProvider(_thread);
    final results = _ref.read(matches).value ?? _noResults;
    var found = results.messages;
    final picked = _ref.read(search).picked;
    final next = const StepSearchResult()(
      count: found.length,
      at: found.indexWhere((m) => m.gid == picked),
      by: by,
      hasMore: results.hasMore,
    );
    if (next == null) return null;
    if (next >= found.length) {
      _ref.read(search.notifier).loadMore();
      try {
        found = (await _ref.read(matches.future)).messages;
      } on Exception {
        return null; // The results say so.
      }
      if (next >= found.length) return null;
      // Typed on, gone elsewhere or closed while it loaded.
      if (_ref.read(search).picked != picked) return null;
    }
    _ref.read(search.notifier).pick(found[next]);
    return found[next];
  }
}

/// One more than [limit] is asked for, to know whether more are stored.
/// A failed search is thrown, so it surfaces as the provider's error.
Future<ChatSearchResults> _search(
  Ref ref,
  String accountId,
  String? chatGid,
  String query,
  int limit,
) async {
  if (query.trim().isEmpty) return _noResults;
  final period = ref.watch(chatSearchPeriodProvider(accountId));
  final result = await ref
      .watch(chatRepositoryProvider)
      .searchMessages(
        accountId,
        chatGid: chatGid,
        query: query,
        since: period.since(DateTime.now()),
        limit: limit + 1,
      );
  return switch (result) {
    Ok(:final value) => (
      messages: value.take(limit).toList(),
      hasMore: value.length > limit,
    ),
    Err(:final failure) => throw failure,
  };
}

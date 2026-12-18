import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/di/providers.dart';
import '../../../../core/domain/entities/account.dart';
import '../../../../core/domain/value_objects/provider_type.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/util/fold_text.dart';
import '../../domain/entities/zentao_chat_hit.dart';
import '../../domain/entities/zentao_person.dart';
import '../../domain/entities/zentao_search_hit.dart';
import '../../domain/repositories/zentao_chat_search.dart';
import '../../domain/usecases/build_zentao_search_index.dart';
import '../../domain/usecases/list_zentao_search_docs.dart';
import '../../domain/usecases/list_zentao_search_people.dart';
import '../../domain/usecases/search_zentao.dart';
import '../../domain/usecases/search_zentao_messages.dart';
import '../../domain/value_objects/zentao_search_index.dart';
import '../../domain/value_objects/zentao_search_kind.dart';
import '../../domain/value_objects/zentao_search_results.dart';
import 'zentao_board_providers.dart';
import 'zentao_doc_providers.dart';

/// The chat's stored messages, through the port the composition root wires.
final zentaoChatSearchProvider = Provider<ZenTaoChatSearch>(
  (ref) => getIt<ZenTaoChatSearch>(),
);

/// Shows a found chat message in the chat view. Wired in by the app, so the
/// tool opens chat without importing it; null (tests) leaves messages out.
typedef OpenZenTaoChatMessage =
    void Function(WidgetRef ref, ZenTaoChatHit message);

final openZenTaoChatMessageProvider = Provider<OpenZenTaoChatMessage?>(
  (ref) => null,
);

/// Opens the one-to-one chat with a found person, wired in by the app like
/// [openZenTaoChatMessageProvider]; null (tests) leaves people out.
typedef OpenZenTaoPerson =
    Future<void> Function(
      BuildContext context,
      WidgetRef ref,
      ZenTaoPerson person,
    );

final openZenTaoPersonProvider = Provider<OpenZenTaoPerson?>((ref) => null);

/// Whether Spotlight is on screen, so its shortcut closes it when it is.
class ZenTaoSpotlightOpen extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool open) => state = open;
}

final zentaoSpotlightOpenProvider = NotifierProvider<ZenTaoSpotlightOpen, bool>(
  ZenTaoSpotlightOpen.new,
);

/// The ZenTao accounts Spotlight searches: the active workspace's.
final zentaoSpotlightAccountsProvider = Provider<List<Account>>(
  (ref) => [
    for (final a in ref.watch(sortedActiveAccountsProvider))
      if (a.providerType == ProviderType.zentao) a,
  ],
);

/// What is typed in Spotlight. It outlives the dialog, as the tab and the
/// results do: closed halfway through a search, Spotlight reopens on it.
class ZenTaoSpotlightQuery extends Notifier<String> {
  @override
  String build() => '';

  void set(String query) => state = query;
}

final zentaoSpotlightQueryProvider =
    NotifierProvider<ZenTaoSpotlightQuery, String>(ZenTaoSpotlightQuery.new);

/// The tab picked under the field: one kind of result, or all (null).
class ZenTaoSpotlightTab extends Notifier<ZenTaoSearchKind?> {
  @override
  ZenTaoSearchKind? build() => null;

  void set(ZenTaoSearchKind? kind) => state = kind;
}

final zentaoSpotlightTabProvider =
    NotifierProvider<ZenTaoSpotlightTab, ZenTaoSearchKind?>(
      ZenTaoSpotlightTab.new,
    );

/// The cached documents of the searched accounts; read again on each opening
/// (see `refreshZenTaoSpotlight`).
final zentaoSpotlightDocsProvider = FutureProvider<ZenTaoDocSearchSource>(
  (ref) => ListZenTaoSearchDocs(ref.watch(zenTaoDocRepositoryProvider))([
    for (final a in ref.watch(zentaoSpotlightAccountsProvider)) a.id,
  ]),
);

/// The users of the searched accounts, as chat knows them; read again on
/// each opening (see `refreshZenTaoSpotlight`).
final zentaoSpotlightPeopleProvider = FutureProvider<ZenTaoPeopleSource>((
  ref,
) async {
  if (ref.watch(openZenTaoPersonProvider) == null) {
    return (people: const <ZenTaoPerson>[], failure: null);
  }
  return ListZenTaoSearchPeople(ref.watch(zentaoChatSearchProvider))([
    for (final a in ref.watch(zentaoSpotlightAccountsProvider)) a.id,
  ]);
});

/// Builds Spotlight's index, remembering the text it folded. Folding the
/// synced tickets' titles takes longer than a frame, and the index is built
/// again on each opening, as each source is read again, and on every change
/// of the tickets. Unlike the index, it outlives the dialog, so an opening
/// folds only what changed since the last.
final zentaoSpotlightIndexBuilderProvider = Provider<BuildZenTaoSearchIndex>(
  (ref) => BuildZenTaoSearchIndex(memo: FoldTextMemo()),
);

/// Everything Spotlight searches locally, folded once per change of the data
/// rather than per keystroke.
final zentaoSpotlightIndexProvider = Provider.autoDispose<ZenTaoSearchIndex>((
  ref,
) {
  final accounts = ref.watch(zentaoSpotlightAccountsProvider);
  return ref.watch(zentaoSpotlightIndexBuilderProvider)(
    accounts: [for (final a in accounts) (id: a.id, label: a.handle)],
    tickets: ref.watch(ticketsProvider).asData?.value ?? const [],
    people:
        ref.watch(zentaoSpotlightPeopleProvider).asData?.value.people ??
        const [],
    docs: ref.watch(zentaoSpotlightDocsProvider).asData?.value.docs ?? const [],
    products: [
      for (final a in accounts)
        ...?ref.watch(zentaoProductsProvider(a.id)).asData?.value,
    ],
    projects: [
      for (final a in accounts)
        ...?ref.watch(zentaoProjectsProvider(a.id)).asData?.value,
    ],
  );
});

const _search = SearchZenTao();

/// Everything the query matched locally, per kind.
final zentaoSpotlightResultsProvider =
    Provider.autoDispose<ZenTaoSearchResults>(
      (ref) => _search(
        ref.watch(zentaoSpotlightIndexProvider),
        ref.watch(zentaoSpotlightQueryProvider),
      ),
    );

/// The local matches the picked tab shows.
final zentaoSpotlightHitsProvider = Provider.autoDispose<List<ZenTaoSearchHit>>(
  (ref) => _search.shown(
    ref.watch(zentaoSpotlightResultsProvider),
    ref.watch(zentaoSpotlightTabProvider),
  ),
);

final _searchMessagesProvider = Provider<SearchZenTaoMessages>(
  (ref) => SearchZenTaoMessages(ref.watch(zentaoChatSearchProvider)),
);

/// Chat messages are searched in the database: a pause in typing goes by
/// before each search.
const _messageDebounce = Duration(milliseconds: 250);

const ZenTaoMessageSearch _noMessages = (hits: [], failure: null);

/// The newest stored chat messages matching the query, across the searched
/// accounts (enough for the Messages tab). A newer query replaces a search
/// still running; switching tabs does not search again, and each opening
/// searches again (see `refreshZenTaoSpotlight`).
final zentaoSpotlightMessagesProvider = FutureProvider<ZenTaoMessageSearch>((
  ref,
) async {
  final query = ref.watch(zentaoSpotlightQueryProvider);
  final accounts = ref.watch(zentaoSpotlightAccountsProvider);
  final search = ref.watch(_searchMessagesProvider);
  if (ref.watch(openZenTaoChatMessageProvider) == null ||
      !search.searches(query)) {
    return _noMessages;
  }
  var replaced = false;
  ref.onDispose(() => replaced = true);
  await Future<void>.delayed(_messageDebounce);
  if (replaced) return _noMessages;
  return search([for (final a in accounts) a.id], query);
});

/// The found messages the picked tab shows: none on another kind's tab.
final zentaoSpotlightMessageHitsProvider =
    Provider.autoDispose<List<ZenTaoSearchHit>>((ref) {
      final tab = ref.watch(zentaoSpotlightTabProvider);
      if (tab != null && tab != ZenTaoSearchKind.messages) return const [];
      final hits = ref.watch(zentaoSpotlightMessagesProvider).value?.hits;
      return [
        for (final m
            in ref
                .watch(_searchMessagesProvider)
                .shown(hits ?? const [], onTab: tab != null))
          ZenTaoMessageHit(m),
      ];
    });

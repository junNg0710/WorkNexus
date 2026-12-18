import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/di/providers.dart';
import '../../domain/entities/zentao_search_hit.dart';
import '../../domain/repositories/zentao_server_search.dart';
import '../../domain/usecases/search_zentao_server.dart';
import '../../domain/value_objects/zentao_search_kind.dart';
import 'zentao_board_providers.dart';
import 'zentao_spotlight_providers.dart';

// Spotlight's view over all its sources at once: what the servers find, the
// tabs, whether a source failed, and reading them again on each opening.

/// Reads Spotlight's sources again as it opens, so what was synced or
/// received since it last closed is found too; the results it closed with
/// stay on screen meanwhile.
void refreshZenTaoSpotlight(WidgetRef ref) => ref
  ..invalidate(zentaoSpotlightDocsProvider)
  ..invalidate(zentaoSpotlightPeopleProvider)
  ..invalidate(zentaoSpotlightMessagesProvider)
  ..invalidate(zentaoSpotlightServerProvider);

/// ZenTao's own search, as the app wires it.
final zentaoServerSearchProvider = Provider<ZenTaoServerSearch>(
  (ref) => getIt<ZenTaoServerSearch>(),
);

final _searchServerProvider = Provider<SearchZenTaoServer>(
  (ref) => SearchZenTaoServer(ref.watch(zentaoServerSearchProvider)),
);

/// Each server search is a request to every account: a longer pause in
/// typing than for messages goes by first.
const _serverDebounce = Duration(milliseconds: 400);

/// What ZenTao's own search finds for the query on every account, fetched
/// onto this device — the fallback for what is not synced. A newer query
/// replaces a search still running; each opening searches again.
final zentaoSpotlightServerProvider = FutureProvider<ZenTaoServerFind>((
  ref,
) async {
  final query = ref.watch(zentaoSpotlightQueryProvider).trim();
  final accounts = ref.watch(zentaoSpotlightAccountsProvider);
  final search = ref.watch(_searchServerProvider);
  final ZenTaoServerFind none = (query: query, hits: [], failure: null);
  if (!search.searches(query)) return none;
  var replaced = false;
  ref.onDispose(() => replaced = true);
  await Future<void>.delayed(_serverDebounce);
  if (replaced) return none;
  return search([for (final a in accounts) a.id], query, stale: () => replaced);
});

/// The servers' finds for the query as it is now: while a changed query is
/// searched, the finds of the one before are not shown (Enter would open
/// one of them).
final _serverHitsNowProvider = Provider.autoDispose<List<ZenTaoSearchHit>>((
  ref,
) {
  final found = ref.watch(zentaoSpotlightServerProvider).value;
  final query = ref.watch(zentaoSpotlightQueryProvider).trim();
  return found != null && found.query == query ? found.hits : const [];
});

/// The servers' finds the picked tab shows: what the local search does not
/// show already, none on another kind's tab.
final zentaoSpotlightServerHitsProvider =
    Provider.autoDispose<List<ZenTaoSearchHit>>((ref) {
      final tab = ref.watch(zentaoSpotlightTabProvider);
      if (tab != null && tab != ZenTaoSearchKind.server) return const [];
      return ref
          .watch(_searchServerProvider)
          .shown(
            ref.watch(_serverHitsNowProvider),
            ref.watch(zentaoSpotlightResultsProvider),
            onTab: tab != null,
          );
    });

/// How many the server's tab shows.
final zentaoSpotlightServerCountProvider = Provider.autoDispose<int>(
  (ref) => ref
      .watch(_searchServerProvider)
      .shown(
        ref.watch(_serverHitsNowProvider),
        ref.watch(zentaoSpotlightResultsProvider),
        onTab: true,
      )
      .length,
);

/// Whether a source of results failed (synced tickets, people, products,
/// projects, cached documents, chat messages, the servers' search): the
/// others still show, with a note that some are missing.
final zentaoSpotlightPartialFailureProvider = Provider.autoDispose<bool>((ref) {
  final docs = ref.watch(zentaoSpotlightDocsProvider);
  final people = ref.watch(zentaoSpotlightPeopleProvider);
  final messages = ref.watch(zentaoSpotlightMessagesProvider);
  final server = ref.watch(zentaoSpotlightServerProvider);
  final containers = [
    for (final a in ref.watch(zentaoSpotlightAccountsProvider)) ...[
      ref.watch(zentaoProductsProvider(a.id)),
      ref.watch(zentaoProjectsProvider(a.id)),
    ],
  ];
  return ref.watch(ticketsProvider).hasError ||
      docs.hasError ||
      docs.asData?.value.failure != null ||
      people.hasError ||
      people.asData?.value.failure != null ||
      messages.hasError ||
      messages.asData?.value.failure != null ||
      server.hasError ||
      server.asData?.value.failure != null ||
      containers.any((source) => source.hasError);
});

/// The tabs under the field, in order: All (null), then each kind with
/// something to show — and the picked one, so it stays while typing.
final zentaoSpotlightTabsProvider =
    Provider.autoDispose<List<ZenTaoSearchKind?>>((ref) {
      final results = ref.watch(zentaoSpotlightResultsProvider);
      final messages = ref.watch(zentaoSpotlightMessagesProvider).value?.hits;
      final server = ref.watch(zentaoSpotlightServerCountProvider);
      final picked = ref.watch(zentaoSpotlightTabProvider);
      return [
        null,
        for (final kind in ZenTaoSearchKind.values)
          if (kind == picked ||
              switch (kind) {
                ZenTaoSearchKind.messages => messages?.isNotEmpty ?? false,
                ZenTaoSearchKind.server => server > 0,
                _ => results.has(kind),
              })
            kind,
      ];
    });

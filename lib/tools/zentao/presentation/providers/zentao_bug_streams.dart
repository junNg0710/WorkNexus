import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/domain/adapters/provider_adapter.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/provider_type.dart';
import '../../../../core/domain/value_objects/zentao_board_status.dart';
import '../../../../core/domain/value_objects/zentao_bug_column.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../../../../core/util/cancel_signal.dart';
import '../../../../core/util/synthetic_labels.dart';
import '../../../../shared/board/domain/entities/paged_view_state.dart';
import '../../../../shared/board/domain/usecases/find_left_view_tickets.dart';
import '../../../../shared/board/domain/usecases/merge_view_pages.dart';
import '../../../../shared/board/domain/usecases/scope_paged_view_tickets.dart';
import '../../../../shared/board/domain/usecases/scope_provider_tickets.dart';
import '../../../../shared/board/domain/value_objects/paged_view_loads.dart';
import '../../../../shared/board/presentation/paged_views_controller.dart';
import '../../domain/value_objects/zentao_bug_browse_type.dart';
import '../../domain/value_objects/zentao_bug_stream.dart';
import 'zentao_board_providers.dart';
import 'zentao_data_providers.dart';

/// The views loaded as soon as a product's bug board opens. [ZenTaoBugStream.all]
/// only feeds the Closed column, so it waits until that column is shown; on
/// the Related-to-me tab ([related]) one merged view feeds every column.
List<ZenTaoBugStream> _openingStreams({required bool related}) => related
    ? const [ZenTaoBugStream.relatedToMe]
    : const [
        ZenTaoBugStream.unconfirmed,
        ZenTaoBugStream.unresolved,
        ZenTaoBugStream.toClose,
      ];

/// [product]'s stored bugs among [tickets], against what its views have
/// loaded ([streams]): what the board shows of them, and which stored rows a
/// view showed to be out of date.
PagedViewScopeQuery<ZenTaoBugStream> zentaoBugViewsQuery({
  required List<Ticket> tickets,
  required ZenTaoProductSelection product,
  required Map<ZenTaoBugStream, PagedViewState> streams,
  required bool related,
}) => PagedViewScopeQuery(
  tickets: const ScopeProviderTickets()(
    tickets: tickets,
    accountId: product.accountId,
    providerType: ProviderType.zentao,
    externalType: 'bug',
    membershipLabel: zentaoProductLabel(product.productId),
    slice: null,
  ),
  loads: PagedViewLoads.of(streams),
  viewOf: (t) => ZenTaoBugStream.of(zentaoBugColumnFor(t), related: related),
);

/// The selected product's bug views, each paged on its own as its columns
/// scroll to the end (see [PagedViewsController]).
class ZenTaoBugStreamsController extends PagedViewsController<ZenTaoBugStream> {
  @override
  Map<ZenTaoBugStream, PagedViewState> build() {
    // Moving to or from Assigned to me starts every view over: it loads
    // other views.
    final related = ref.watch(zentaoBugRelatedProvider);
    // Bugs are listed per product only: without one there is nothing to page.
    final none = ref.watch(selectedZenTaoProductProvider) == null;
    return open(
      views: ZenTaoBugStream.values,
      opening: none ? const [] : _openingStreams(related: related),
      finished: none,
    );
  }

  @override
  Future<Result<ViewPage>> fetchPage(
    ZenTaoBugStream view, {
    required int page,
    required int limit,
    required CancelSignal cancel,
  }) async {
    final product = ref.read(selectedZenTaoProductProvider);
    if (product == null) {
      return const Err(CancelledFailure('No product is selected'));
    }
    final pages = ref.read(zentaoViewPagesProvider);
    Future<Result<ViewPage>> fetch(String code, int page) =>
        pages.syncProductBugsPage(
          accountId: product.accountId,
          productId: product.productId,
          browseType: code,
          page: page,
          limit: limit,
          cancel: cancel,
        );
    if (view.also.isEmpty) return fetch(view.code, page);
    // A view made of several (Related to me) is read whole, each of its views
    // to its own end, as one page. Paged together, page N of each would not
    // be the top of their merged order (a later page of one can sort before
    // an earlier page of another), and a view that ran out would be fetched
    // again: ZenTao answers a page past the end with its first.
    return const MergeViewPages()(
      await Future.wait([
        for (final code in view.codes) _wholeView((p) => fetch(code, p)),
      ]),
    );
  }

  /// Reads again the stored bugs the status views just showed to be out of
  /// date, so the database (and the board drawn from it before the views
  /// load) says what ZenTao lists. Not on Related to me: it leaves out the
  /// bugs that do not concern the user, which are not stale at all.
  @override
  void reloaded() {
    final product = ref.read(selectedZenTaoProductProvider);
    final tickets = ref.read(ticketsProvider).asData?.value;
    if (product == null || tickets == null) return;
    if (ref.read(zentaoBugRelatedProvider)) return;
    final left = const FindLeftViewTickets<ZenTaoBugStream>()(
      zentaoBugViewsQuery(
        tickets: tickets,
        product: product,
        streams: state,
        related: false,
      ),
    );
    // A row that cannot be read keeps what it had; the board leaves it out
    // whenever its view has loaded, as before.
    if (left.isNotEmpty) {
      unawaited(
        ref
            .read(zentaoViewPagesProvider)
            .rereadTickets(
              left,
              boardLabel: zentaoProductLabel(product.productId),
            ),
      );
    }
  }

  /// Every page of one view, one after another, as a single last page.
  static Future<Result<ViewPage>> _wholeView(
    Future<Result<ViewPage>> Function(int page) fetch,
  ) async {
    final tickets = <Ticket>[];
    for (var page = 1; ; page++) {
      final res = await fetch(page);
      switch (res) {
        case Err():
          return res;
        case Ok(:final value):
          tickets.addAll(value.tickets);
          // An empty page ends it too: a view that claims more but sends
          // nothing must not be asked forever.
          if (!value.hasMore || value.tickets.isEmpty) {
            return Ok(
              ViewPage(tickets: tickets, total: value.total, hasMore: false),
            );
          }
      }
    }
  }
}

final zentaoBugStreamsProvider =
    NotifierProvider.autoDispose<
      ZenTaoBugStreamsController,
      Map<ZenTaoBugStream, PagedViewState>
    >(ZenTaoBugStreamsController.new);

/// What has been loaded of the view [column] draws on.
final zentaoBugColumnStreamProvider = Provider.autoDispose
    .family<PagedViewState, ZenTaoBugColumn>(
      (ref, column) =>
          ref.watch(zentaoBugStreamsProvider)[ZenTaoBugStream.of(
            column,
            related: ref.watch(zentaoBugRelatedProvider),
          )] ??
          const PagedViewState(),
    );

/// The ids of every bug the board's views have loaded — loading until each
/// opening view has its first page (the board shows the product's cached bugs
/// meanwhile) and while a refresh loads them over, an error when none of them
/// could be loaded.
final zentaoBugSliceProvider = Provider.autoDispose<AsyncValue<Set<String>>>((
  ref,
) {
  if (ref.watch(selectedZenTaoProductProvider) == null) {
    return const AsyncData(<String>{});
  }
  final streams = ref.watch(zentaoBugStreamsProvider);
  final opening = [
    for (final s in _openingStreams(
      related: ref.watch(zentaoBugRelatedProvider),
    ))
      ?streams[s],
  ];
  if (opening.every((s) => s.failure != null)) {
    final failure = opening.first.failure;
    if (failure != null) return AsyncError(failure, StackTrace.current);
  }
  if (opening.any((s) => s.refreshing || (!s.started && s.failure == null))) {
    return const AsyncLoading();
  }
  return AsyncData({for (final s in streams.values) ...s.ids});
});

/// Whether a column on screen can still load more bugs, now or once its failed
/// page is retried — the board then stays up even while every loaded bug is
/// filtered out (or none loaded), so its columns can fetch further pages and a
/// failed one shows its Retry.
final zentaoBugHasMoreProvider = Provider.autoDispose<bool>((ref) {
  final streams = ref.watch(zentaoBugStreamsProvider);
  final related = ref.watch(zentaoBugRelatedProvider);
  final closedShown =
      ref.watch(zentaoBugTabProvider) == ZenTaoBugBrowseType.all;
  // Only the views the columns on screen draw on: one not loaded yet counts
  // as having more.
  final shown = {
    for (final column in ZenTaoBugColumn.values)
      if (closedShown || column != ZenTaoBugColumn.closed)
        ZenTaoBugStream.of(column, related: related),
  };
  return shown.any((view) => streams[view]?.hasMore ?? false);
});

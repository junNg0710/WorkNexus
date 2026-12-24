import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/domain/adapters/provider_adapter.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/provider_type.dart';
import '../../../../core/domain/value_objects/zentao_board_status.dart';
import '../../../../core/domain/value_objects/zentao_task_column.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../../../../core/util/cancel_signal.dart';
import '../../../../core/util/synthetic_labels.dart';
import '../../../../shared/board/domain/entities/paged_view_state.dart';
import '../../../../shared/board/domain/usecases/find_left_view_tickets.dart';
import '../../../../shared/board/domain/usecases/scope_paged_view_tickets.dart';
import '../../../../shared/board/domain/usecases/scope_provider_tickets.dart';
import '../../../../shared/board/domain/value_objects/paged_view_loads.dart';
import '../../../../shared/board/presentation/paged_views_controller.dart';
import 'zentao_board_providers.dart';
import 'zentao_data_providers.dart';

/// [execution]'s stored tasks among [tickets], against what its status views
/// have loaded ([streams]): what the board shows of them, and which stored
/// rows a view showed to be out of date.
PagedViewScopeQuery<ZenTaoTaskColumn> zentaoTaskViewsQuery({
  required List<Ticket> tickets,
  required ZenTaoExecutionSelection execution,
  required Map<ZenTaoTaskColumn, PagedViewState> streams,
}) => PagedViewScopeQuery(
  tickets: const ScopeProviderTickets()(
    tickets: tickets,
    accountId: execution.accountId,
    providerType: ProviderType.zentao,
    externalType: 'task',
    membershipLabel: zentaoExecutionLabel(execution.executionId),
    slice: null,
  ),
  loads: PagedViewLoads.of(streams),
  viewOf: zentaoTaskColumnFor,
);

/// The selected execution's task status views — one per column — each paged on
/// its own as its column scrolls to the end (see [PagedViewsController]), so a
/// column of thousands of done or closed tasks never holds up the board.
class ZenTaoTaskStreamsController
    extends PagedViewsController<ZenTaoTaskColumn> {
  @override
  Map<ZenTaoTaskColumn, PagedViewState> build() {
    // Tasks are paged per execution: without one there is nothing to page
    // (a project scope shows the cached tasks as they are).
    final none = ref.watch(selectedZenTaoExecutionProvider) == null;
    return open(
      views: ZenTaoTaskColumn.values,
      opening: none ? const [] : ZenTaoTaskColumn.values,
      finished: none,
    );
  }

  @override
  Future<Result<ViewPage>> fetchPage(
    ZenTaoTaskColumn view, {
    required int page,
    required int limit,
    required CancelSignal cancel,
  }) async {
    final execution = ref.read(selectedZenTaoExecutionProvider);
    if (execution == null) {
      return const Err(CancelledFailure('No execution is selected'));
    }
    return ref
        .read(zentaoViewPagesProvider)
        .syncExecutionTasksPage(
          accountId: execution.accountId,
          executionId: execution.executionId,
          browseType: view.browseType,
          page: page,
          limit: limit,
          cancel: cancel,
        );
  }

  /// Reads again the stored tasks the status views just showed to be out of
  /// date, so the database (and the board drawn from it before the views
  /// load) says what ZenTao lists.
  @override
  void reloaded() {
    final execution = ref.read(selectedZenTaoExecutionProvider);
    final tickets = ref.read(ticketsProvider).asData?.value;
    if (execution == null || tickets == null) return;
    final left = const FindLeftViewTickets<ZenTaoTaskColumn>()(
      zentaoTaskViewsQuery(
        tickets: tickets,
        execution: execution,
        streams: state,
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
              boardLabel: zentaoExecutionLabel(execution.executionId),
            ),
      );
    }
  }
}

final zentaoTaskStreamsProvider =
    NotifierProvider.autoDispose<
      ZenTaoTaskStreamsController,
      Map<ZenTaoTaskColumn, PagedViewState>
    >(ZenTaoTaskStreamsController.new);

/// What has been loaded of [column]'s status view.
final zentaoTaskColumnStreamProvider = Provider.autoDispose
    .family<PagedViewState, ZenTaoTaskColumn>(
      (ref, column) =>
          ref.watch(zentaoTaskStreamsProvider)[column] ??
          const PagedViewState(),
    );

/// The ids of every task the board's views have loaded — loading until each
/// view has its first page (the board shows the execution's cached tasks
/// meanwhile) and while a refresh loads them over, an error when none of
/// them could be loaded.
final zentaoTaskSliceProvider = Provider.autoDispose<AsyncValue<Set<String>>>((
  ref,
) {
  if (ref.watch(selectedZenTaoExecutionProvider) == null) {
    return const AsyncData(<String>{});
  }
  final streams = ref.watch(zentaoTaskStreamsProvider).values;
  if (streams.every((s) => s.failure != null)) {
    final failure = streams.first.failure;
    if (failure != null) return AsyncError(failure, StackTrace.current);
  }
  if (streams.any((s) => s.refreshing || (!s.started && s.failure == null))) {
    return const AsyncLoading();
  }
  return AsyncData({for (final s in streams) ...s.ids});
});

/// Whether a task column can still load more, now or once its failed page is
/// retried — the board then stays up even while every loaded task is filtered
/// out (or none loaded), so its columns can fetch further pages and a failed
/// one shows its Retry.
final zentaoTaskHasMoreProvider = Provider.autoDispose<bool>(
  (ref) => ref.watch(zentaoTaskStreamsProvider).values.any((s) => s.hasMore),
);

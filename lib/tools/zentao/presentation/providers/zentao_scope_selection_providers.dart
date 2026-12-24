import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/adapters/provider_adapter.dart';
import '../../../../core/settings/pinned_execution.dart';
import 'zentao_recent_scopes_providers.dart';

// The product the Bugs page shows and the execution the Tasks page shows.
// Switching either also records it, and the one left, in the side pane's
// Recent.

class ZenTaoProductSelection {
  const ZenTaoProductSelection({
    required this.accountId,
    required this.productId,
    required this.productName,
  });

  final String accountId;
  final String productId;
  final String productName;
}

class SelectedZenTaoProduct extends Notifier<ZenTaoProductSelection?> {
  @override
  ZenTaoProductSelection? build() => null;

  /// Opens [product]'s bug board; the one already open stays as it is, so its
  /// loaded pages are kept (the toolbar's Refresh starts it over). Both it
  /// and the one left go to the side pane's Recent.
  void select(ProviderProduct product) {
    final left = state;
    if (left?.accountId == product.accountId && left?.productId == product.id) {
      return;
    }
    state = ZenTaoProductSelection(
      accountId: product.accountId,
      productId: product.id,
      productName: product.name,
    );
    recordRecentProducts(
      ref,
      accountId: product.accountId,
      opened: product.id,
      left: switch (left) {
        final l? => (accountId: l.accountId, id: l.productId),
        null => null,
      },
    );
  }

  void clear() => state = null;
}

final selectedZenTaoProductProvider =
    NotifierProvider<SelectedZenTaoProduct, ZenTaoProductSelection?>(
      SelectedZenTaoProduct.new,
    );

class ZenTaoExecutionSelection {
  const ZenTaoExecutionSelection({
    required this.accountId,
    required this.projectId,
    required this.executionId,
    required this.executionName,
  });

  final String accountId;
  final String projectId;
  final String executionId;
  final String executionName;
}

class SelectedZenTaoExecution extends Notifier<ZenTaoExecutionSelection?> {
  @override
  ZenTaoExecutionSelection? build() => null;

  /// Opens [execution]'s task board; the one already open stays as it is, so
  /// its loaded pages are kept (the toolbar's Refresh starts it over). Both
  /// it and the one left go to the side pane's Recent.
  void select(ProviderExecution execution) {
    final left = state;
    if (left?.accountId == execution.accountId &&
        left?.executionId == execution.id) {
      return;
    }
    state = ZenTaoExecutionSelection(
      accountId: execution.accountId,
      projectId: execution.projectId,
      executionId: execution.id,
      executionName: execution.name,
    );
    recordRecentExecutions(
      ref,
      opened: PinnedExecution(
        accountId: execution.accountId,
        projectId: execution.projectId,
        executionId: execution.id,
        name: execution.name,
      ),
      left: switch (left) {
        final l? => PinnedExecution(
          accountId: l.accountId,
          projectId: l.projectId,
          executionId: l.executionId,
          name: l.executionName,
        ),
        null => null,
      },
    );
  }

  void clear() => state = null;
}

final selectedZenTaoExecutionProvider =
    NotifierProvider<SelectedZenTaoExecution, ZenTaoExecutionSelection?>(
      SelectedZenTaoExecution.new,
    );

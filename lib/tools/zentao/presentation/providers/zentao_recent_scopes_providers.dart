import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/settings/app_settings.dart';
import '../../../../core/settings/pinned_execution.dart';
import '../../domain/usecases/record_recent_scope.dart';

// An account's recent products (Bugs) and executions (Tasks) are kept with
// the app's view modes, as the detail's pin is: they last across restarts
// without a settings column of their own. Each is a JSON list under its own
// key, newest first.
String _key(String page, String accountId) => 'zentao.recent.$page.$accountId';
const _bugs = 'bugs';
const _tasks = 'tasks';

/// The ids of the products an account opened lately on Bugs, newest first.
final zentaoRecentProductIdsProvider = Provider.autoDispose
    .family<List<String>, String>((ref, accountId) {
      final raw = ref.watch(
        appSettingsProvider.select((s) => s.viewModes[_key(_bugs, accountId)]),
      );
      return [
        for (final e in _decode(raw))
          if (e is String) e,
      ];
    });

/// The executions an account opened lately on Tasks, newest first, with
/// what it takes to show and reopen one (see [PinnedExecution]).
final zentaoRecentExecutionsProvider = Provider.autoDispose
    .family<List<PinnedExecution>, String>((ref, accountId) {
      final raw = ref.watch(
        appSettingsProvider.select((s) => s.viewModes[_key(_tasks, accountId)]),
      );
      return [
        for (final e in _decode(raw))
          if (e is Map<String, dynamic>) ?_execution(e),
      ];
    });

/// Remembers that [opened] was opened on Bugs, and [left] (the product open
/// before, of the same or another account) was left.
void recordRecentProducts(
  Ref ref, {
  required String accountId,
  required String opened,
  ({String accountId, String id})? left,
}) {
  final settings = ref.read(appSettingsProvider.notifier);
  void put(String account, String id, {String? after}) {
    final next = const RecordRecentScope()(
      ref.read(zentaoRecentProductIdsProvider(account)),
      opened: id,
      left: after,
      keyOf: (x) => x,
    );
    settings.setViewMode(_key(_bugs, account), jsonEncode(next));
  }

  final same = left?.accountId == accountId;
  put(accountId, opened, after: same ? left?.id : null);
  if (left case final l? when !same) put(l.accountId, l.id);
}

/// Remembers that [opened] was opened on Tasks, and [left] (the execution
/// open before, of the same or another account) was left.
void recordRecentExecutions(
  Ref ref, {
  required PinnedExecution opened,
  PinnedExecution? left,
}) {
  final settings = ref.read(appSettingsProvider.notifier);
  void put(PinnedExecution first, {PinnedExecution? after}) {
    final next = const RecordRecentScope()(
      ref.read(zentaoRecentExecutionsProvider(first.accountId)),
      opened: first,
      left: after,
      keyOf: (x) => x.key,
    );
    settings.setViewMode(
      _key(_tasks, first.accountId),
      jsonEncode([for (final e in next) e.toJson()]),
    );
  }

  final same = left?.accountId == opened.accountId;
  put(opened, after: same ? left : null);
  if (left case final l? when !same) put(l);
}

/// A kept list; empty when none was kept, or when what was kept no longer
/// reads as one (an older or hand-edited value): recents are only a
/// convenience, and the next switch writes a good one.
List<Object?> _decode(String? raw) {
  if (raw == null || raw.isEmpty) return const [];
  try {
    return switch (jsonDecode(raw)) {
      final List<Object?> list => list,
      _ => const [],
    };
  } on FormatException {
    return const [];
  }
}

PinnedExecution? _execution(Map<String, dynamic> json) => switch (json) {
  {
    'accountId': final String accountId,
    'projectId': final String projectId,
    'executionId': final String executionId,
    'name': final String name,
  } =>
    PinnedExecution(
      accountId: accountId,
      projectId: projectId,
      executionId: executionId,
      name: name,
    ),
  _ => null,
};

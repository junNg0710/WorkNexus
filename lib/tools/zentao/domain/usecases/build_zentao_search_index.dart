import '../../../../core/domain/adapters/provider_adapter.dart';
import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/provider_type.dart';
import '../../../../core/util/fold_text.dart';
import '../entities/zentao_person.dart';
import '../entities/zentao_search_hit.dart';
import '../value_objects/zentao_search_index.dart';

/// Folds what Spotlight searches into a [ZenTaoSearchIndex]: the synced ZenTao
/// tickets of [accounts], their people, cached documents, products and
/// projects, and the executions the synced tickets sit in (ZenTao lists
/// executions per project on demand, so the tickets are the only local record
/// of them).
class BuildZenTaoSearchIndex {
  /// With a [memo], a build folds only what the build before did not: the
  /// index is built again whenever a source changes, mostly over the same
  /// text. Without one, every build folds everything.
  const BuildZenTaoSearchIndex({this.memo});

  final FoldTextMemo? memo;

  static const _plain = FoldText();

  String _fold(String text) => memo?.call(text) ?? _plain(text);

  ZenTaoSearchIndex call({
    required List<ZenTaoSearchAccount> accounts,
    List<Ticket> tickets = const [],
    List<ZenTaoPerson> people = const [],
    List<ZenTaoDocHit> docs = const [],
    List<ProviderProduct> products = const [],
    List<ProviderProject> projects = const [],
  }) {
    final ids = {for (final a in accounts) a.id};
    final ours = [
      for (final t in tickets)
        if (t.providerType == ProviderType.zentao && ids.contains(t.accountId))
          t,
    ];
    final projectNames = {
      for (final p in projects)
        if (ids.contains(p.accountId)) '${p.accountId}:${p.id}': p.name,
    };
    final index = ZenTaoSearchIndex(
      accounts: accounts,
      tickets: [
        for (final t in ours)
          ZenTaoSearchEntry(
            ZenTaoSearchHit.ticket(t),
            text: _fold(t.title),
            key: _fold(t.externalKey),
            at: t.updatedAt ?? t.createdAt,
          ),
      ],
      people: [
        for (final p in people)
          if (ids.contains(p.accountId))
            ZenTaoSearchEntry(
              ZenTaoSearchHit.person(p),
              text: _fold(p.name),
              key: _fold(p.login),
            ),
      ],
      docs: [
        for (final d in docs)
          if (ids.contains(d.accountId))
            ZenTaoSearchEntry(d, text: _fold(d.doc.title)),
      ],
      executions: _executions(ours, projectNames),
      products: [
        for (final p in products)
          if (ids.contains(p.accountId))
            ZenTaoSearchEntry(ZenTaoSearchHit.product(p), text: _fold(p.name)),
      ],
      projects: [
        for (final p in projects)
          if (ids.contains(p.accountId))
            ZenTaoSearchEntry(ZenTaoSearchHit.project(p), text: _fold(p.name)),
      ],
    );
    memo?.sweep();
    return index;
  }

  /// One entry per execution a ticket names, the most recently changed
  /// ticket's execution first.
  List<ZenTaoSearchEntry> _executions(
    List<Ticket> tickets,
    Map<String, String> projectNames,
  ) {
    final seen = <String, ZenTaoSearchEntry>{};
    for (final t in tickets) {
      final (id, name, projectId, projectName) = switch (t.providerEntity) {
        ZenTaoTaskEntity(
          :final execution,
          :final executionName,
          :final project,
        ) =>
          (execution, executionName, project, null),
        ZenTaoBugEntity(
          :final execution,
          :final executionName,
          :final project,
          :final projectName,
        ) =>
          (execution, executionName, project, projectName),
        _ => (null, null, null, null),
      };
      // ZenTao writes `0` for "none".
      if (id == null || id == '0' || name == null || name.trim().isEmpty) {
        continue;
      }
      final key = '${t.accountId}:$id';
      final at = t.updatedAt ?? t.createdAt;
      final known = seen[key];
      if (known != null && !_newer(at, known.at)) continue;
      final project = projectId == null || projectId == '0' ? '' : projectId;
      seen[key] = ZenTaoSearchEntry(
        ZenTaoSearchHit.execution(
          ProviderExecution(
            id: id,
            name: name.trim(),
            projectId: project,
            accountId: t.accountId,
          ),
          projectName: projectNames['${t.accountId}:$project'] ?? projectName,
        ),
        text: _fold(name),
        at: at,
      );
    }
    return seen.values.toList();
  }

  static bool _newer(DateTime? a, DateTime? b) =>
      a != null && (b == null || a.isAfter(b));
}

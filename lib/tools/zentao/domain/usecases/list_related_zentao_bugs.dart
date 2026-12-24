import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';

/// The bugs reported against a ZenTao task, among [tickets] (those this
/// device has), newest first. Bugs it has never loaded are not known.
class ListRelatedZenTaoBugs {
  const ListRelatedZenTaoBugs();

  List<Ticket> call(Ticket task, Iterable<Ticket> tickets) {
    if ((task.externalType ?? '').toLowerCase() != 'task') return const [];
    final key = task.externalKey.trim();
    final bugs = [
      for (final t in tickets)
        if (t.accountId == task.accountId &&
            switch (t.providerEntity) {
              ZenTaoBugEntity(task: final of?) => of.trim() == key,
              _ => false,
            })
          t,
    ];
    bugs.sort(
      (a, b) =>
          (int.tryParse(b.externalKey) ?? 0) -
          (int.tryParse(a.externalKey) ?? 0),
    );
    return bugs;
  }
}

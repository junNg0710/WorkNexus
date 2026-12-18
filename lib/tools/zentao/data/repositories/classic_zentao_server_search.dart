import 'package:dio/dio.dart';

import '../../../../core/data/mappers/mappers.dart';
import '../../../../core/domain/adapters/zentao_ticket_service.dart';
import '../../../../core/domain/repositories/ticket_repository.dart';
import '../../../../core/domain/value_objects/zentao_ticket_id.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../../../../shared/sync/data/sync_coordinator.dart';
import '../../domain/entities/zentao_doc_summary.dart';
import '../../domain/entities/zentao_search_hit.dart';
import '../../domain/entities/zentao_server_match.dart';
import '../../domain/repositories/zentao_doc_repository.dart';
import '../../domain/repositories/zentao_server_search.dart';
import '../datasources/zentao_client.dart';
import '../datasources/zentao_search_remote.dart';
import '../mappers/zentao_search_index_mapper.dart';

/// [ZenTaoServerSearch] over ZenTao's classic `search-index` page (REST v1
/// has no search). What it finds is fetched through the same paths as
/// opening a ticket or document by link, so it lands in the local store.
class ClassicZenTaoServerSearch implements ZenTaoServerSearch {
  const ClassicZenTaoServerSearch(
    this._coordinator,
    this._tickets,
    this._ticketService,
    this._docs,
  );

  final SyncCoordinator _coordinator;
  final TicketRepository _tickets;
  final ZenTaoTicketService _ticketService;
  final ZenTaoDocRepository _docs;

  @override
  Future<Result<List<ZenTaoServerMatch>>> find(
    String accountId,
    String words,
  ) async {
    final client = await _coordinator.rawClientFor(accountId);
    if (client is! ZenTaoClient) {
      return const Err(AuthFailure('ZenTao account is not signed in'));
    }
    try {
      final payload = await ZenTaoSearchRemote(client).search(words);
      final matches = mapZenTaoSearchIndex(payload, accountId: accountId);
      if (matches == null) {
        return const Err(ParseFailure('ZenTao sent no search results'));
      }
      return Ok(matches);
    } on Failure catch (failure) {
      return Err(failure);
    } on DioException catch (e) {
      return Err(NetworkFailure(e.message ?? 'ZenTao search failed', cause: e));
    }
  }

  @override
  Future<Result<ZenTaoSearchHit>> load(ZenTaoServerMatch match) =>
      match.type == 'doc' ? _loadDoc(match) : _loadTicket(match);

  Future<Result<ZenTaoSearchHit>> _loadTicket(ZenTaoServerMatch m) async {
    final id = zenTaoTicketId(m.accountId, m.type, m.id);
    if (await _tickets.getTicket(id) case final kept?) {
      return Ok(ZenTaoSearchHit.ticket(kept));
    }
    final fetched = await _ticketService.fetchZenTaoTicket(
      // The account is named, so its host is not needed to find it.
      host: '',
      type: m.type,
      id: m.id,
      accountId: m.accountId,
    );
    final String storedId;
    switch (fetched) {
      case Ok(:final value):
        storedId = value;
      case Err(:final failure):
        return Err(failure);
    }
    return switch (await _tickets.getTicket(storedId)) {
      final stored? => Ok(ZenTaoSearchHit.ticket(stored)),
      null => Err(NotFoundFailure('ZenTao ${m.type} ${m.id} was not stored')),
    };
  }

  Future<Result<ZenTaoSearchHit>> _loadDoc(ZenTaoServerMatch m) async {
    if (await _docs.watchDoc(m.accountId, m.id).first == null) {
      final db = _coordinator.db;
      final row = await (db.select(
        db.accounts,
      )..where((a) => a.id.equals(m.accountId))).getSingleOrNull();
      if (row == null) {
        return Err(NotFoundFailure('No account ${m.accountId}'));
      }
      final refreshed = await _docs.refreshDoc(accountFromRow(row), m.id);
      if (refreshed case Err(:final failure)) return Err(failure);
    }
    return switch (await _docs.watchDoc(m.accountId, m.id).first) {
      final doc? => Ok(
        ZenTaoSearchHit.doc(
          accountId: m.accountId,
          doc: ZenTaoDocSummary(id: doc.id, title: doc.title, libId: doc.libId),
        ),
      ),
      null => Err(NotFoundFailure('ZenTao document ${m.id} was not stored')),
    };
  }
}

import 'package:drift/drift.dart';

import '../../../../core/database/database.dart';

/// The CI jobs kept on this computer, as the server's JSON.
class CiJobLocalDatasource {
  CiJobLocalDatasource(this._db);

  final AppDatabase _db;

  Stream<String?> watch(String server, String id) =>
      (_db.select(_db.cachedCiJobs)
            ..where((t) => t.server.equals(server) & t.id.equals(id)))
          .watchSingleOrNull()
          .map((row) => row?.json);

  Future<void> put(String server, String id, String json, DateTime at) => _db
      .into(_db.cachedCiJobs)
      .insertOnConflictUpdate(
        CachedCiJobsCompanion.insert(
          server: server,
          id: id,
          json: json,
          fetchedAt: at,
        ),
      );
}

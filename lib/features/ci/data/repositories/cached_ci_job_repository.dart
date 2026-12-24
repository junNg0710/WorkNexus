import 'dart:convert';

import '../../../../core/domain/entities/ci_job.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../../../../core/tools/ci_jobs.dart';
import '../../domain/entities/ci_server.dart';
import '../../domain/repositories/ci_job_repository.dart';
import '../datasources/ci_api_datasource.dart';
import '../datasources/ci_job_local_datasource.dart';
import '../mappers/ci_job_mapper.dart';
import 'ci_failures.dart';

/// Jobs kept in the local database, read from the server when asked, and the
/// last read of each in memory so a card scrolled back into view draws at
/// once.
class CachedCiJobRepository implements CiJobRepository {
  CachedCiJobRepository({
    required this._local,
    required this._api,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final CiJobLocalDatasource _local;
  final CiApiDatasource _api;
  final DateTime Function() _now;

  final _memory = <(String, String), CiJob>{};
  final _readAt = <(String, String), DateTime>{};
  final _reading = <(String, String), Future<Result<void>>>{};

  @override
  CiJob? cached(CiServer server, String id) => _memory[(server.baseUrl, id)];

  @override
  Stream<CiJob?> watch(CiServer server, String id) =>
      _local.watch(server.baseUrl, id).distinct().map((json) {
        if (json == null) return null;
        final job = _parse(json);
        if (job != null) _memory[(server.baseUrl, id)] = job;
        return job;
      });

  @override
  Future<Result<void>> refresh(
    CiServer server,
    String id, {
    Duration fresh = Duration.zero,
  }) {
    final key = (server.baseUrl, id);
    final at = _readAt[key];
    if (at != null && _now().difference(at) < fresh) {
      return Future.value(const Ok(null));
    }
    // Two cards of the same job ask once. The callback returns nothing: a
    // future it returned (the one removed, this very one) would be waited
    // for.
    return _reading[key] ??= _read(server, id).whenComplete(() {
      _reading.remove(key);
    });
  }

  Future<Result<void>> _read(CiServer server, String id) async {
    try {
      final json = await _api.job(server.baseUrl, id);
      final at = _now();
      await _local.put(server.baseUrl, id, jsonEncode(json), at);
      _readAt[(server.baseUrl, id)] = at;
      return const Ok(null);
    } catch (e) {
      return Err(ciFailureOf(e, 'Reading the CI job'));
    }
  }

  @override
  Future<Result<void>> run(
    CiServer server,
    String id,
    CiJobCommand command,
  ) async {
    if (server.apiKey.isEmpty) {
      return const Err(AuthFailure('No API key is set up for the CI server'));
    }
    try {
      await _api.command(server.baseUrl, id, command, apiKey: server.apiKey);
    } catch (e) {
      return Err(ciFailureOf(e, 'The CI command'));
    }
    return refresh(server, id);
  }

  static CiJob? _parse(String json) {
    try {
      final data = jsonDecode(json);
      return data is Map<String, dynamic> ? CiJobMapper.fromJson(data) : null;
    } on FormatException {
      return null;
    }
  }
}

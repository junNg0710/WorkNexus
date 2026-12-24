import 'dart:convert';

import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../../../../core/platform/credential_store.dart';
import '../../domain/entities/ci_server.dart';
import '../../domain/repositories/ci_server_repository.dart';
import '../../domain/value_objects/ci_server_network.dart';
import '../datasources/ci_api_datasource.dart';
import '../mappers/ci_server_network_mapper.dart';
import 'ci_failures.dart';

/// Keeps the CI server — address and key — as one keychain item, read once a
/// session.
class CredentialCiServerRepository implements CiServerRepository {
  CredentialCiServerRepository(this._store, this._api);

  static const _ref = 'ci:server';

  final CredentialStore _store;
  final CiApiDatasource _api;
  Result<CiServer?>? _cached;

  @override
  Future<Result<CiServer?>> load() async {
    if (_cached case final cached?) return cached;
    final result = await _read();
    if (result.isOk) _cached = result;
    return result;
  }

  Future<Result<CiServer?>> _read() async {
    try {
      final raw = await _store.read(_ref);
      if (raw == null || raw.isEmpty) return const Ok(null);
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return const Ok(null);
      final baseUrl = json['baseUrl'];
      if (baseUrl is! String || baseUrl.isEmpty) return const Ok(null);
      final apiKey = json['apiKey'];
      return Ok(
        CiServer(baseUrl: baseUrl, apiKey: apiKey is String ? apiKey : ''),
      );
    } on FormatException {
      return const Ok(null);
    } catch (e) {
      return Err(StorageFailure('Could not read the CI server', cause: e));
    }
  }

  @override
  Future<Result<void>> save(CiServer server) async {
    try {
      await _store.write(
        _ref,
        jsonEncode({'baseUrl': server.baseUrl, 'apiKey': server.apiKey}),
      );
      _cached = Ok(server);
      return const Ok(null);
    } catch (e) {
      return Err(StorageFailure('Could not save the CI server', cause: e));
    }
  }

  @override
  Future<Result<void>> clear() async {
    try {
      await _store.delete(_ref);
      _cached = const Ok(null);
      return const Ok(null);
    } catch (e) {
      return Err(StorageFailure('Could not remove the CI server', cause: e));
    }
  }

  @override
  Future<Result<void>> check(CiServer server) async {
    try {
      await _api.health(server.baseUrl);
      return const Ok(null);
    } catch (e) {
      return Err(ciFailureOf(e, 'Reaching the CI server'));
    }
  }

  @override
  Future<Result<CiServerNetwork>> network(CiServer server) async {
    try {
      return Ok(
        CiServerNetworkMapper.fromJson(await _api.status(server.baseUrl)),
      );
    } catch (e) {
      return Err(ciFailureOf(e, 'Reading the CI server status'));
    }
  }
}

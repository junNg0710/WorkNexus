import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/domain/value_objects/ci_job_state.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/tools/ci_jobs.dart';
import 'package:work_nexus/features/ci/data/datasources/ci_api_datasource.dart';
import 'package:work_nexus/features/ci/data/datasources/ci_job_local_datasource.dart';
import 'package:work_nexus/features/ci/data/repositories/cached_ci_job_repository.dart';
import 'package:work_nexus/features/ci/domain/entities/ci_server.dart';

import 'ci_job_fixtures.dart';

class _Api extends Mock implements CiApiDatasource {}

class _Local extends Mock implements CiJobLocalDatasource {}

const _server = CiServer(baseUrl: 'https://ci.example.com', apiKey: 'k');

void main() {
  late _Api api;
  late _Local local;
  late DateTime now;
  late CachedCiJobRepository jobs;
  late StreamController<String?> stored;

  setUpAll(() {
    registerFallbackValue(CiJobCommand.retry);
    registerFallbackValue(DateTime(2026));
  });

  setUp(() {
    api = _Api();
    local = _Local();
    now = DateTime(2026, 12, 18, 9);
    stored = StreamController<String?>.broadcast();
    jobs = CachedCiJobRepository(local: local, api: api, now: () => now);
    when(() => local.watch(any(), any())).thenAnswer((_) => stored.stream);
    when(
      () => local.put(any(), any(), any(), any()),
    ).thenAnswer((i) async => stored.add(i.positionalArguments[2] as String));
    when(
      () => api.job(any(), any()),
    ).thenAnswer((_) async => sampleCiJobJson(state: 'running'));
  });

  tearDown(() => stored.close());

  test('keeps what the server says, then has it at once', () async {
    final seen = jobs.watch(_server, 'j-1').first;
    final read = await jobs.refresh(_server, 'j-1');
    expect(read.isOk, isTrue);
    expect((await seen)?.state, CiJobState.running);
    expect(jobs.cached(_server, 'j-1')?.number, 472);
    verify(
      () => local.put('https://ci.example.com', 'j-1', any(), now),
    ).called(1);
  });

  test('asks the server again only once it is no longer fresh', () async {
    await jobs.refresh(_server, 'j-1');
    await jobs.refresh(_server, 'j-1', fresh: const Duration(seconds: 15));
    now = now.add(const Duration(seconds: 16));
    await jobs.refresh(_server, 'j-1', fresh: const Duration(seconds: 15));
    verify(() => api.job('https://ci.example.com', 'j-1')).called(2);
  });

  test('two cards of one job ask once', () async {
    await Future.wait([
      jobs.refresh(_server, 'j-1'),
      jobs.refresh(_server, 'j-1'),
    ]);
    verify(() => api.job(any(), any())).called(1);
  });

  test("a server that can't be reached is a failure, not an error", () async {
    when(() => api.job(any(), any())).thenThrow(
      DioException(
        requestOptions: RequestOptions(),
        type: DioExceptionType.connectionTimeout,
        message: 'Timed out',
      ),
    );
    final read = await jobs.refresh(_server, 'j-1');
    expect(read.failureOrNull, isA<NetworkFailure>());
    verifyNever(() => local.put(any(), any(), any(), any()));
  });

  test('a command goes with the key, then the job is read again', () async {
    when(
      () => api.command(any(), any(), any(), apiKey: any(named: 'apiKey')),
    ).thenAnswer((_) async {});
    final done = await jobs.run(_server, 'j-1', CiJobCommand.cancel);
    expect(done.isOk, isTrue);
    verify(
      () => api.command(
        'https://ci.example.com',
        'j-1',
        CiJobCommand.cancel,
        apiKey: 'k',
      ),
    ).called(1);
    verify(() => api.job(any(), 'j-1')).called(1);
  });

  test(
    'no key, no command; the server\'s own message when it refuses',
    () async {
      final keyless = await jobs.run(
        const CiServer(baseUrl: 'https://ci.example.com'),
        'j-1',
        CiJobCommand.retry,
      );
      expect(keyless.failureOrNull, isA<AuthFailure>());
      when(
        () => api.command(any(), any(), any(), apiKey: any(named: 'apiKey')),
      ).thenThrow(
        DioException(
          requestOptions: RequestOptions(),
          response: Response(
            requestOptions: RequestOptions(),
            statusCode: 409,
            data: {
              'error': {'code': 'conflict', 'message': 'Already finished'},
            },
          ),
        ),
      );
      final refused = await jobs.run(_server, 'j-1', CiJobCommand.cancel);
      expect(refused.failureOrNull?.message, 'Already finished');
    },
  );

  test('a kept copy that is not a job is nothing', () async {
    final seen = jobs.watch(_server, 'j-1').first;
    stored.add(jsonEncode(['not', 'a', 'job']));
    expect(await seen, isNull);
  });
}

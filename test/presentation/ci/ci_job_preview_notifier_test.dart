import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/domain/entities/ci_job.dart';
import 'package:work_nexus/core/domain/value_objects/ci_job_state.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/tools/ci_jobs.dart';
import 'package:work_nexus/features/ci/domain/entities/ci_server.dart';
import 'package:work_nexus/features/ci/domain/repositories/ci_job_repository.dart';
import 'package:work_nexus/features/ci/domain/repositories/ci_server_repository.dart';
import 'package:work_nexus/features/ci/presentation/providers/ci_providers.dart';

const _url = 'https://ci.example.com/#/jobs/j-1';
const _server = CiServer(baseUrl: 'https://ci.example.com', apiKey: 'k');

/// Keeps one job; each read answers [answer] and, when it is a job, stores
/// it as the server's.
class _Jobs implements CiJobRepository {
  _Jobs({this.kept});

  CiJob? kept;
  Object answer = const CiJob(id: 'j-1', state: CiJobState.running);
  final reads = <Duration>[];
  final _stored = StreamController<CiJob?>.broadcast();

  @override
  CiJob? cached(CiServer server, String id) => kept;

  @override
  Stream<CiJob?> watch(CiServer server, String id) => _stored.stream;

  @override
  Future<Result<void>> refresh(
    CiServer server,
    String id, {
    Duration fresh = Duration.zero,
  }) async {
    reads.add(fresh);
    final answer = this.answer;
    if (answer is Failure) return Err(answer);
    if (answer is CiJob) _stored.add(answer);
    return const Ok(null);
  }

  @override
  Future<Result<void>> run(
    CiServer server,
    String id,
    CiJobCommand command,
  ) async => const Ok(null);
}

void main() {
  late _Jobs jobs;
  late ProviderContainer container;
  late ProviderSubscription<CiJobPreview> shown;

  Future<void> show(WidgetTester tester, {CiServer? server = _server}) async {
    container = ProviderContainer(
      overrides: [
        ciServerProvider.overrideWith((ref) async => server),
        ciJobRepositoryProvider.overrideWithValue(jobs),
      ],
    );
    shown = container.listen(ciJobPreviewProvider(_url), (_, _) {});
    // The server is read; the card, reading the job, is built for it; the
    // job is read and kept.
    await tester.pump();
    container.read(ciJobPreviewProvider(_url));
    await tester.pump();
  }

  CiJobPreview now() => container.read(ciJobPreviewProvider(_url));

  testWidgets('a kept finished job shows at once and is read again', (
    tester,
  ) async {
    jobs = _Jobs(
      kept: const CiJob(id: 'j-1', state: CiJobState.failed),
    );
    jobs.answer = const CiJob(id: 'j-1', state: CiJobState.succeeded);
    await show(tester);
    expect(now().job?.state, CiJobState.succeeded);
    expect(jobs.reads, [const Duration(minutes: 1)]);
    // Over: nothing more to wait for.
    await tester.pump(const Duration(minutes: 5));
    expect(jobs.reads, hasLength(1));
    container.dispose();
  });

  testWidgets('a running job is read every 15 s while shown, never after', (
    tester,
  ) async {
    jobs = _Jobs(
      kept: const CiJob(id: 'j-1', state: CiJobState.running),
    );
    await show(tester);
    expect(now().job?.state, CiJobState.running);
    expect(jobs.reads, [const Duration(seconds: 15)]);
    await tester.pump(const Duration(seconds: 15));
    await tester.pump(const Duration(seconds: 15));
    expect(jobs.reads, hasLength(3));

    jobs.answer = const CiJob(id: 'j-1', state: CiJobState.succeeded);
    await tester.pump(const Duration(seconds: 15));
    expect(now().job?.state, CiJobState.succeeded);
    await tester.pump(const Duration(minutes: 2));
    expect(jobs.reads, hasLength(4), reason: 'it finished');

    jobs.answer = const CiJob(id: 'j-1', state: CiJobState.running);
    shown.close();
    await tester.pump();
    await tester.pump(const Duration(minutes: 2));
    expect(jobs.reads, hasLength(4), reason: 'off the screen');
    container.dispose();
  });

  testWidgets('a server out of reach: a page, asked less and less often', (
    tester,
  ) async {
    jobs = _Jobs()..answer = const NetworkFailure('offline');
    await show(tester);
    expect(now().known, isFalse);
    for (final wait in [30, 60, 120, 120]) {
      await tester.pump(Duration(seconds: wait - 1));
      final before = jobs.reads.length;
      await tester.pump(const Duration(seconds: 1));
      expect(jobs.reads, hasLength(before + 1), reason: 'after $wait s');
    }

    jobs.answer = const CiJob(id: 'j-1', state: CiJobState.queued);
    await tester.pump(const Duration(minutes: 2));
    expect(now().known, isTrue);
    expect(now().job?.state, CiJobState.queued);
    container.dispose();
  });

  testWidgets('no server set up, or another one: a page, never read', (
    tester,
  ) async {
    jobs = _Jobs();
    await show(tester, server: null);
    expect(now().known, isFalse);
    container.dispose();

    await show(
      tester,
      server: const CiServer(baseUrl: 'https://ci.other.test'),
    );
    expect(now().known, isFalse);
    expect(jobs.reads, isEmpty);
    container.dispose();
  });

  test("a job link's server address is the set-up server's, whatever the "
      "link's scheme or port; none for another host", () async {
    final container = ProviderContainer(
      overrides: [ciServerProvider.overrideWith((ref) async => _server)],
    );
    addTearDown(container.dispose);
    await container.read(ciServerProvider.future);
    expect(
      container.read(
        ciJobOriginProvider('http://ci.example.com:8080/#/jobs/j-1'),
      ),
      'https://ci.example.com',
    );
    expect(
      container.read(
        ciJobOriginProvider('https://other.example.com/#/jobs/j-1'),
      ),
      isNull,
    );
  });

  test("a phone's address for the server is read once a run, for every "
      'job link to it, and not for another host', () async {
    final servers = _Servers();
    when(() => servers.network(_server)).thenAnswer(
      (_) async => const Ok((
        landingUrl: 'http://ci-box.local:8080',
        lanAddress: '10.0.0.5',
      )),
    );
    final container = ProviderContainer(
      overrides: [
        ciServerProvider.overrideWith((ref) async => _server),
        ciServerRepositoryProvider.overrideWithValue(servers),
      ],
    );
    addTearDown(container.dispose);
    for (final id in ['j-1', 'j-2']) {
      container.listen(
        ciJobLanOriginProvider('https://ci.example.com/#/jobs/$id'),
        (_, _) {},
      );
    }
    await container.read(ciServerLanOriginProvider.future);
    for (final id in ['j-1', 'j-2']) {
      expect(
        container.read(
          ciJobLanOriginProvider('https://ci.example.com/#/jobs/$id'),
        ),
        'http://10.0.0.5:8080',
      );
    }
    expect(
      container.read(
        ciJobLanOriginProvider('https://other.example.com/#/jobs/j-1'),
      ),
      isNull,
    );
    verify(() => servers.network(_server)).called(1);
  });

  test('a failed read is none, so the server address is used', () async {
    final servers = _Servers();
    when(
      () => servers.network(_server),
    ).thenAnswer((_) async => const Err(NetworkFailure('unreachable')));
    final container = ProviderContainer(
      overrides: [
        ciServerProvider.overrideWith((ref) async => _server),
        ciServerRepositoryProvider.overrideWithValue(servers),
      ],
    );
    addTearDown(container.dispose);
    expect(await container.read(ciServerLanOriginProvider.future), isNull);
  });
}

class _Servers extends Mock implements CiServerRepository {}

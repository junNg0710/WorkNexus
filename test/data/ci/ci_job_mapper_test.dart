import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/value_objects/ci_job_state.dart';
import 'package:work_nexus/features/ci/data/mappers/ci_job_mapper.dart';

import 'ci_job_fixtures.dart';

void main() {
  test('reads a finished build: its run, legs and uploads', () {
    final job = CiJobMapper.fromJson(sampleCiJobJson());
    expect(job.id, 'j-sample-472');
    expect(job.number, 472);
    expect(job.action, 'Build the app');
    expect(job.state, CiJobState.succeeded);
    expect(job.branch, 'feat/sample-branch');
    expect(job.environment, 'test');
    expect(job.startedBy, 'tester');
    expect(job.legs.map((l) => l.platform), ['android', 'ios']);
    expect(job.legs.first.machine, 'Builder-1');
    expect(
      job.legs.first.finishedAt?.difference(job.legs.first.startedAt!),
      const Duration(minutes: 14),
    );
    expect(job.uploads.map((u) => u.platform), ['android', 'ios']);
    expect(
      job.uploads.first.installUrl,
      'https://appdistribution.example.com/i/android',
    );
    expect(job.uploads.first.size, isNull, reason: 'the server has none');
  });

  test('a job outside a run has a leg for each platform it was asked for', () {
    final json = sampleCiJobJson(state: 'running')
      ..remove('run')
      ..['machine'] = 'Builder-3';
    final job = CiJobMapper.fromJson(json);
    expect(job.legs.map((l) => (l.platform, l.state, l.machine)), [
      ('android', CiJobState.running, 'Builder-3'),
      ('ios', CiJobState.running, 'Builder-3'),
    ]);
  });

  test('what is missing or of another type is left out', () {
    final job = CiJobMapper.fromJson({
      'id': 'j-1',
      'run_number': 'not a number',
      'state': 'failed',
      'merge_request': 'none',
      'firebase_uploads': ['not', 'a', 'map'],
      'failure': '  ',
      'created_at': 'yesterday',
    });
    expect(job.number, isNull);
    expect(job.action, '');
    expect(job.state, CiJobState.failed);
    expect(job.branch, isNull);
    expect(job.uploads, isEmpty);
    expect(job.legs, isEmpty);
    expect(job.failure, isNull);
    expect(job.createdAt, isNull);
  });

  test("reads the files the job built, and an upload's size from them", () {
    final job = CiJobMapper.fromJson(
      sampleCiJobJson(
        artifacts: {
          'sample-1.0.0-1.apk': 2048,
          'sample-1.0.0-1.ipa': '1024',
          ' ': 1,
          'notes.txt': 'large',
        },
      ),
    );
    expect(job.files, {
      'sample-1.0.0-1.apk': 2048,
      'sample-1.0.0-1.ipa': 1024,
      'notes.txt': null,
    });
    expect(job.uploads.map((u) => u.size), [2048, 1024]);
  });
}

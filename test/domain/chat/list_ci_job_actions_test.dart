import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/ci_job.dart';
import 'package:work_nexus/core/domain/entities/ci_upload.dart';
import 'package:work_nexus/core/domain/value_objects/ci_job_state.dart';
import 'package:work_nexus/features/chat/domain/usecases/list_ci_job_actions.dart';

const _uploads = [
  CiUpload(file: 'a.apk', platform: 'android', installUrl: 'https://x/a'),
  CiUpload(file: 'a.ipa', platform: 'ios', installUrl: 'https://x/i'),
];

const _link = (
  host: 'ci.example.com',
  origin: 'https://ci.example.com',
  id: 'j',
);

List<CiJobActionKind> _kinds(CiJobActions actions) => [
  for (final a in actions.more) a.kind,
];

void main() {
  const list = ListCiJobActions();

  test('a finished build: install, then download, copy, open, run again', () {
    final actions = list(
      const CiJob(id: 'j', state: CiJobState.succeeded, uploads: _uploads),
      _link,
    );
    expect(actions.main?.kind, CiJobActionKind.install);
    expect(_kinds(actions), [
      CiJobActionKind.download,
      CiJobActionKind.download,
      CiJobActionKind.copyInstallLink,
      CiJobActionKind.openInCi,
      CiJobActionKind.runAgain,
    ]);
    expect(actions.more.first.file, 'a.apk');
  });

  test('a finished build with nothing uploaded has nothing to install', () {
    final actions = list(
      const CiJob(id: 'j', state: CiJobState.succeeded),
      _link,
    );
    expect(actions.main, isNull);
    expect(_kinds(actions), [
      CiJobActionKind.openInCi,
      CiJobActionKind.runAgain,
    ]);
  });

  test('a running build: its log; a waiting one: run now; both cancel', () {
    final running = list(
      const CiJob(id: 'j', state: CiJobState.running),
      _link,
    );
    final queued = list(const CiJob(id: 'j', state: CiJobState.queued), _link);
    expect(running.main?.kind, CiJobActionKind.viewLog);
    expect(queued.main?.kind, CiJobActionKind.runNow);
    for (final actions in [running, queued]) {
      expect(_kinds(actions), [
        CiJobActionKind.openInCi,
        CiJobActionKind.copyLink,
        CiJobActionKind.cancel,
      ]);
    }
  });

  test('a failed or cancelled build: its log, then retry first', () {
    for (final state in [CiJobState.failed, CiJobState.cancelled]) {
      final actions = list(CiJob(id: 'j', state: state), _link);
      expect(actions.main?.kind, CiJobActionKind.viewLog);
      expect(_kinds(actions), [
        CiJobActionKind.retry,
        CiJobActionKind.openInCi,
        CiJobActionKind.copyLink,
      ]);
    }
  });

  test('a build only on the CI server can be installed and downloaded from '
      'it; its Firebase links are only for one uploaded', () {
    final actions = list(
      const CiJob(id: 'j', state: CiJobState.succeeded, files: {'a.apk': 1}),
      _link,
    );
    expect(actions.main?.kind, CiJobActionKind.install);
    expect(_kinds(actions), [
      CiJobActionKind.download,
      CiJobActionKind.openInCi,
      CiJobActionKind.runAgain,
    ]);
  });

  test('an unsigned build installs nowhere, yet downloads; other files '
      'the job kept are not builds', () {
    final actions = list(
      const CiJob(
        id: 'j',
        state: CiJobState.succeeded,
        files: {'a-unsigned.ipa': 1, 'notes.txt': 1},
      ),
      _link,
    );
    expect(actions.main, isNull);
    expect(
      [for (final a in actions.more) (a.kind, a.file)],
      [
        (CiJobActionKind.download, 'a-unsigned.ipa'),
        (CiJobActionKind.openInCi, null),
        (CiJobActionKind.runAgain, null),
      ],
    );
  });
}

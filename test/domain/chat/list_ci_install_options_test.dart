import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/ci_job.dart';
import 'package:work_nexus/core/domain/entities/ci_upload.dart';
import 'package:work_nexus/core/domain/value_objects/ci_job_state.dart';
import 'package:work_nexus/features/chat/domain/usecases/choose_ci_install.dart';
import 'package:work_nexus/features/chat/domain/usecases/list_ci_install_options.dart';
import 'package:work_nexus/features/chat/domain/value_objects/ci_install_option.dart';

const _link = (
  host: 'ci.example.com',
  origin: 'https://ci.example.com',
  id: 'j-472',
);
const _apk = 'sample 1.0.0.apk';
const _ipa = 'sample 1.0.0.ipa';

CiJob _job({
  Map<String, int?> files = const {_apk: 2048, _ipa: 1024},
  List<CiUpload> uploads = const [
    CiUpload(
      file: _apk,
      platform: 'android',
      installUrl: 'https://appdistribution.example.com/i/android',
    ),
  ],
}) => CiJob(
  id: 'j-472',
  state: CiJobState.succeeded,
  files: files,
  uploads: uploads,
);

void main() {
  const list = ListCiInstallOptions();
  const choose = ChooseCiInstall();

  test('Android then iOS, each from where it can be installed', () {
    final [android, ios] = list(_job(), _link);
    expect(android, (
      platform: 'android',
      file: _apk,
      size: 2048,
      firebaseUrl: 'https://appdistribution.example.com/i/android',
      localUrl: 'https://ci.example.com/j-472/sample%201.0.0.apk',
      fileUrl: 'https://ci.example.com/j-472/sample%201.0.0.apk',
    ));
    expect(ios.firebaseUrl, isNull, reason: 'not uploaded to Firebase');
    expect(ios.fileUrl, 'https://ci.example.com/j-472/sample%201.0.0.ipa');
  });

  test("iOS installs through its own installer: the server's manifest for "
      'the job and file, encoded inside the link', () {
    final local = list(_job(), _link).last.localUrl;
    final outer = Uri.parse(local ?? '');
    expect(outer.scheme, 'itms-services');
    expect(outer.queryParameters['action'], 'download-manifest');
    final manifest = Uri.parse(outer.queryParameters['url'] ?? '');
    expect(manifest.origin, 'https://ci.example.com');
    expect(manifest.path, '/manifest.plist');
    expect(manifest.queryParameters, {'ipa': 'j-472/$_ipa'});
    // Encoded twice: nothing of the manifest's own query is left bare.
    expect(local, isNot(contains('?ipa=')));
    expect(local, contains('%252F'));
  });

  test('no iOS from the server without https, nor for an unsigned build', () {
    const http = (
      host: 'ci.example.com',
      origin: 'http://ci.example.com',
      id: 'j-472',
    );
    expect(list(_job(), http).map((o) => o.platform), ['android']);
    final unsigned = _job(files: {'app-unsigned.ipa': 1}, uploads: const []);
    expect(list(unsigned, _link), isEmpty);
  });

  test('an app bundle installs only from Firebase', () {
    final bundle = _job(files: {'app.aab': 1}, uploads: const []);
    expect(list(bundle, _link), isEmpty);
  });

  test('a build only on Firebase has nothing to fetch from the server', () {
    final [android] = list(_job(files: const {}), _link);
    expect(android.firebaseUrl, isNotNull);
    expect(android.localUrl, isNull);
    expect(android.fileUrl, isNull);
  });

  test('the uploaded build of a platform comes before another', () {
    final job = _job(
      files: const {'a-unsigned.ipa': 1, 'b.ipa': 2},
      uploads: const [
        CiUpload(file: 'b.ipa', platform: 'ios', installUrl: 'https://f/b'),
      ],
    );
    expect(list(job, _link).single.file, 'b.ipa');
  });

  group('what Install shows', () {
    final options = list(_job(), _link);

    test('at first: the first platform, from Firebase where uploaded', () {
      final choice = choose(options, (platform: null, source: null));
      expect(choice?.option.platform, 'android');
      expect(choice?.source, CiInstallSource.firebase);
      expect(choice?.link, 'https://appdistribution.example.com/i/android');
    });

    test('the platform and source picked, where the build has it', () {
      final local = choose(options, (
        platform: 'android',
        source: CiInstallSource.local,
      ));
      expect(local?.link, 'https://ci.example.com/j-472/sample%201.0.0.apk');
      // iOS is not on Firebase: the server, though Firebase was picked.
      final ios = choose(options, (
        platform: 'ios',
        source: CiInstallSource.firebase,
      ));
      expect(ios?.source, CiInstallSource.local);
      expect(ios?.link, startsWith('itms-services://'));
    });

    test('a platform no longer built: the first one; nothing: nothing', () {
      expect(
        choose(options, (platform: 'web', source: null))?.option.platform,
        'android',
      );
      expect(choose(const [], (platform: null, source: null)), isNull);
    });
  });

  test("an APK's code reaches the server at its network address when it "
      'gives one; its download and iOS keep the server address', () {
    final [android, ios] = list(
      _job(),
      _link,
      lanOrigin: 'http://10.0.0.5:8080',
    );
    expect(android.localUrl, 'http://10.0.0.5:8080/j-472/sample%201.0.0.apk');
    expect(android.fileUrl, 'https://ci.example.com/j-472/sample%201.0.0.apk');
    expect(ios.localUrl, list(_job(), _link).last.localUrl);
  });
}

import '../../../../core/domain/entities/ci_job.dart';
import '../../../../core/domain/value_objects/ci_build_file.dart';
import '../../../../core/domain/value_objects/ci_job_link.dart';
import '../value_objects/ci_install_option.dart';

/// The builds a finished CI job offers to install, Android then iOS, each
/// only when a phone can install it from somewhere: Firebase, where it was
/// uploaded there, or the CI server, which serves the files it lists at
/// `<server>/<job id>/<file>`.
///
/// From the server: an APK straight from that link, at the server's
/// [lanOrigin] when it gives one (a phone often cannot look up its `.local`
/// name); an IPA through iOS's own installer, which reads
/// `manifest.plist?ipa=<job id>/<file>` from the server and only over https. An `-unsigned.ipa` installs nowhere, and an
/// app bundle only through a store.
class ListCiInstallOptions {
  const ListCiInstallOptions();

  static const _platforms = ['android', 'ios'];

  List<CiInstallOption> call(
    CiJob job,
    CiJobLink link, {
    String? lanOrigin,
  }) => [
    for (final platform in _platforms) ?_option(job, link, platform, lanOrigin),
  ];

  CiInstallOption? _option(
    CiJob job,
    CiJobLink link,
    String platform,
    String? lanOrigin,
  ) {
    final uploaded = {
      for (final upload in job.uploads) upload.file: ?upload.installUrl,
    };
    final files = {
      ...job.files.keys,
      ...job.uploads.map((u) => u.file),
    }.where((file) => ciFilePlatform(file) == platform);
    String? local(String file) => _localUrl(job, link, file, lanOrigin);
    final file =
        files.where(uploaded.containsKey).firstOrNull ??
        files.where((file) => local(file) != null).firstOrNull;
    if (file == null) return null;
    final upload = job.uploads.where((u) => u.file == file).firstOrNull;
    return (
      platform: platform,
      file: file,
      size: job.files[file] ?? upload?.size,
      firebaseUrl: uploaded[file],
      localUrl: local(file),
      fileUrl: job.files.containsKey(file) ? ciJobFileUrl(link, file) : null,
    );
  }

  static String? _localUrl(
    CiJob job,
    CiJobLink link,
    String file,
    String? lanOrigin,
  ) {
    if (!job.files.containsKey(file)) return null;
    final name = file.toLowerCase();
    if (name.endsWith('.apk')) {
      return ciJobFileUrl((
        host: link.host,
        origin: lanOrigin ?? link.origin,
        id: link.id,
      ), file);
    }
    final https = Uri.tryParse(link.origin)?.scheme == 'https';
    if (!name.endsWith('.ipa') || name.contains('-unsigned') || !https) {
      return null;
    }
    final manifest =
        '${link.origin}/manifest.plist'
        '?ipa=${Uri.encodeComponent('${link.id}/$file')}';
    return 'itms-services://?action=download-manifest'
        '&url=${Uri.encodeComponent(manifest)}';
  }
}

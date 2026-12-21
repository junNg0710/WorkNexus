import '../value_objects/ci_install_option.dart';

/// Which of [options] Install shows for what the person last [pick]ed: that
/// platform, else the first; that source where the build has it, else
/// Firebase where it was uploaded, else the CI server. Null when there is
/// nothing to install.
class ChooseCiInstall {
  const ChooseCiInstall();

  CiInstallChoice? call(List<CiInstallOption> options, CiInstallPick pick) {
    if (options.isEmpty) return null;
    final option = options
        .where((o) => o.platform == pick.platform)
        .followedBy(options)
        .first;
    final firebase = option.firebaseUrl;
    final local = option.localUrl;
    final source = switch (pick.source) {
      CiInstallSource.local when local != null => CiInstallSource.local,
      CiInstallSource.firebase when firebase != null =>
        CiInstallSource.firebase,
      _ when firebase != null => CiInstallSource.firebase,
      _ => CiInstallSource.local,
    };
    final link = source == CiInstallSource.firebase ? firebase : local;
    // An option always has one of the two.
    return link == null ? null : (option: option, source: source, link: link);
  }
}

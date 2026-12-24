/// Where a phone gets a build from.
enum CiInstallSource {
  /// Firebase App Distribution: any network, for testers signed in to it.
  firebase,

  /// The CI server itself, on its own network.
  local,
}

/// One platform's build as Install offers it: its [file] and [size], the
/// link a phone installs it from by each source (null where that source does
/// not have it), and [fileUrl], the file itself on the CI server, for
/// downloading here (null when the server lists no such file).
typedef CiInstallOption = ({
  String platform,
  String file,
  int? size,
  String? firebaseUrl,
  String? localUrl,
  String? fileUrl,
});

/// What the person last picked in a job's Install, either left null until
/// they do.
typedef CiInstallPick = ({String? platform, CiInstallSource? source});

/// What Install shows: one platform's build, the source its code leads to,
/// and that [link].
typedef CiInstallChoice = ({
  CiInstallOption option,
  CiInstallSource source,
  String link,
});

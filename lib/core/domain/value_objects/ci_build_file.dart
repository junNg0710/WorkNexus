/// The platform a file a CI job built installs on, by its kind: `android`
/// for an APK or an app bundle, `ios` for an IPA; null for anything else.
String? ciFilePlatform(String file) =>
    switch (file.split('.').last.toLowerCase()) {
      'apk' || 'aab' => 'android',
      'ipa' => 'ios',
      _ => null,
    };

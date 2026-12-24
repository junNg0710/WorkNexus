import 'package:freezed_annotation/freezed_annotation.dart';

part 'ci_upload.freezed.dart';

/// A build a CI job handed to testers through Firebase App Distribution.
@freezed
abstract class CiUpload with _$CiUpload {
  const factory CiUpload({
    /// Its file (`mobile-4.8.0-312.apk`).
    required String file,

    /// `android` or `ios`, by the file's kind; null for another kind.
    String? platform,

    /// Where a tester installs it from.
    String? installUrl,

    /// How big the file is, when the server says.
    int? size,
  }) = _CiUpload;
}

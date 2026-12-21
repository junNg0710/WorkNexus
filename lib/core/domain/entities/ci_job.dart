import 'package:freezed_annotation/freezed_annotation.dart';

import '../value_objects/ci_job_state.dart';
import 'ci_job_leg.dart';
import 'ci_upload.dart';

part 'ci_job.freezed.dart';

/// A CI job, as its card in a chat shows it: which run of which action, how
/// each platform's leg went, what it built and uploaded and who started it.
@freezed
abstract class CiJob with _$CiJob {
  const factory CiJob({
    required String id,

    /// The run's number ("Build #472"); null for a job not in a run.
    int? number,

    /// The action it ran ("Build the app"); empty when the server names none.
    @Default('') String action,
    required CiJobState state,

    /// The branch it built, when the server says.
    String? branch,

    /// Where it builds for (`test`, `dev`).
    String? environment,
    @Default(<CiJobLeg>[]) List<CiJobLeg> legs,
    @Default(<CiUpload>[]) List<CiUpload> uploads,

    /// The files it built and the server keeps, by name, with their size in
    /// bytes when the server says. A phone on the server's network fetches
    /// them straight from it.
    @Default(<String, int?>{}) Map<String, int?> files,

    /// Who started it, as the server names them.
    String? startedBy,
    DateTime? createdAt,
    DateTime? startedAt,
    DateTime? finishedAt,

    /// Why it failed, when it did and the server says.
    String? failure,

    /// The last line of its log: what it is doing while it runs.
    String? lastLine,
  }) = _CiJob;
}

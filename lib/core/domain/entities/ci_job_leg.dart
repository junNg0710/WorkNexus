import 'package:freezed_annotation/freezed_annotation.dart';

import '../value_objects/ci_job_state.dart';

part 'ci_job_leg.freezed.dart';

/// One platform's part of a CI job, built on a machine of its own.
@freezed
abstract class CiJobLeg with _$CiJobLeg {
  const factory CiJobLeg({
    /// `android`, `ios`, or what else the server builds for.
    required String platform,
    required CiJobState state,
    String? machine,
    DateTime? startedAt,
    DateTime? finishedAt,
  }) = _CiJobLeg;
}

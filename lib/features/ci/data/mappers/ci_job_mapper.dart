import '../../../../core/domain/entities/ci_job.dart';
import '../../../../core/domain/entities/ci_job_leg.dart';
import '../../../../core/domain/entities/ci_upload.dart';
import '../../../../core/domain/value_objects/ci_build_file.dart';
import '../../../../core/domain/value_objects/ci_job_state.dart';

/// The server's JSON for a job (`GET /api/v1/jobs/{id}`) → [CiJob]. Lenient:
/// what is missing or of another type is left out, never an error.
abstract final class CiJobMapper {
  static CiJob fromJson(Map<String, dynamic> json) {
    final params = _map(json['action_params']);
    final state = CiJobState.parse(_str(json['state']));
    final files = {
      for (final MapEntry(:key, :value) in _map(json['artifacts']).entries)
        if (key.trim().isNotEmpty) key.trim(): _int(value),
    };
    final legs = [
      for (final leg in _list(_map(json['run'])['legs'])) ?_leg(_map(leg)),
    ];
    return CiJob(
      id: _str(json['id']) ?? '',
      number: _int(json['run_number']),
      action: _str(json['action_name']) ?? '',
      state: state,
      branch: _str(_map(json['merge_request'])['branch']),
      environment: _str(params['environment']),
      // A job built outside a run has no legs of its own: one for each
      // platform it was asked for, as far as the job itself went.
      legs: legs.isNotEmpty
          ? legs
          : [
              for (final platform in (_str(params['platform']) ?? '').split(
                ',',
              ))
                if (platform.trim().isNotEmpty)
                  CiJobLeg(
                    platform: platform.trim().toLowerCase(),
                    state: state,
                    machine: _str(json['machine']),
                    startedAt: _date(json['started_at']),
                    finishedAt: _date(json['finished_at']),
                  ),
            ],
      uploads: [
        for (final MapEntry(:key, :value) in _map(
          json['firebase_uploads'],
        ).entries)
          if (key.trim().isNotEmpty)
            _upload(key.trim(), _map(value), files[key.trim()]),
      ],
      files: files,
      startedBy: _str(json['created_by']),
      createdAt: _date(json['created_at']),
      startedAt: _date(json['started_at']),
      finishedAt: _date(json['finished_at']),
      failure: _str(json['failure']),
      lastLine: _str(json['last_line']),
    );
  }

  static CiJobLeg? _leg(Map<String, dynamic> json) {
    final platform = _str(json['platform']);
    if (platform == null) return null;
    return CiJobLeg(
      platform: platform.toLowerCase(),
      state: CiJobState.parse(_str(json['state'])),
      machine: _str(json['machine']),
      startedAt: _date(json['started_at']),
      finishedAt: _date(json['finished_at']),
    );
  }

  /// [built]: the file's size in the job's own list of files, which an
  /// upload does not repeat.
  static CiUpload _upload(String file, Map<String, dynamic> json, int? built) =>
      CiUpload(
        file: file,
        platform: ciFilePlatform(file),
        installUrl: _str(json['tester_url']),
        size: _int(json['size']) ?? built,
      );

  static Map<String, dynamic> _map(Object? v) =>
      v is Map<String, dynamic> ? v : const {};

  static List<Object?> _list(Object? v) => v is List ? v : const [];

  static String? _str(Object? v) =>
      v is String && v.trim().isNotEmpty ? v.trim() : null;

  static int? _int(Object? v) => switch (v) {
    final int n => n,
    final String s => int.tryParse(s),
    _ => null,
  };

  static DateTime? _date(Object? v) =>
      v is String ? DateTime.tryParse(v)?.toLocal() : null;
}

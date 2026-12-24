/// A CI job as the server sends it (`GET /api/v1/jobs/{id}`), in the shape
/// it has, with invented values.
Map<String, dynamic> sampleCiJobJson({
  String state = 'succeeded',
  List<Map<String, dynamic>>? legs,
  Map<String, dynamic>? uploads,
  Map<String, dynamic>? artifacts,
  String? failure,
}) => {
  'id': 'j-sample-472',
  'run_number': 472,
  'action_name': 'Build the app',
  'state': state,
  'action_params': {
    'environment': 'test',
    'platform': 'android,ios',
    'build_number': 312,
  },
  'merge_request': {'branch': 'feat/sample-branch'},
  'run': {
    'id': 'r-sample',
    'state': state,
    'platform': 'android,ios',
    'legs':
        legs ??
        [
          {
            'id': 'l-1',
            'state': 'succeeded',
            'platform': 'android',
            'machine': 'Builder-1',
            'started_at': '2026-12-18T01:00:00Z',
            'finished_at': '2026-12-18T01:14:00Z',
            'exit_code': 0,
          },
          {
            'id': 'l-2',
            'state': state,
            'platform': 'ios',
            'machine': 'Builder-2',
            'started_at': '2026-12-18T01:00:00Z',
            'finished_at': state == 'running' ? null : '2026-12-18T01:18:00Z',
          },
        ],
  },
  'firebase_uploads':
      uploads ??
      {
        'sample-1.0.0-1.apk': {
          'status': 'uploaded',
          'tester_url': 'https://appdistribution.example.com/i/android',
        },
        'sample-1.0.0-1.ipa': {
          'status': 'uploaded',
          'tester_url': 'https://appdistribution.example.com/i/ios',
        },
      },
  'created_by': 'tester',
  'created_at': '2026-12-18T00:59:00Z',
  'started_at': '2026-12-18T01:00:00Z',
  'finished_at': '2026-12-18T01:18:00Z',
  'failure': failure,
  'last_line': 'Archiving',
  'artifacts': artifacts ?? <String, dynamic>{},
  'steps': <dynamic>[],
  'warnings': <dynamic>[],
};

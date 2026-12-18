/// Where a CI job is: waiting for a machine, building, or done one way or
/// another.
enum CiJobState {
  queued,
  running,
  succeeded,
  failed,
  cancelled;

  /// Still to finish: worth asking the server about again.
  bool get active => this == queued || this == running;

  /// The server's name for it; a state it does not name yet waits, like
  /// [queued].
  static CiJobState parse(String? name) => switch (name?.trim().toLowerCase()) {
    'running' => running,
    'succeeded' => succeeded,
    'failed' => failed,
    'cancelled' || 'canceled' => cancelled,
    _ => queued,
  };
}

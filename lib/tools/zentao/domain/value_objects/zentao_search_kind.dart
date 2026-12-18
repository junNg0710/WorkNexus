/// The kinds Spotlight's results come in, in the order they show (and their
/// tabs line up).
enum ZenTaoSearchKind {
  tickets,
  people,
  docs,
  executions,
  products,
  projects,
  messages,

  /// Found by ZenTao's own search, not on this device before.
  server,
}

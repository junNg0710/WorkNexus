import Foundation

/// Learning which zone the server writes its times in (`ZenTaoServerClock`).
extension ZenTaoProviderAdapter {
    var serverHost: String { ZenTaoServerClock.host(of: client.baseUrl) }

    func learnServerClock(from entity: ZenTaoEntity) {
        guard let serverClock, let shown = zentaoServerReading(of: entity) else { return }
        serverClock.learn(shown.seconds, host: serverHost, asOf: shown.asOf)
    }

    /// Asks for the detail of the newest of `tickets` while the server's zone is unknown, so that the list being read
    /// is already read on the right clock: one request, once a run at most (a server that never shows its zone is
    /// asked each run).
    func askServerClock(_ type: ZenTaoType, sample tickets: [ZenTaoEntity]) async {
        let id = tickets.map(\.idString).max { (Int($0) ?? 0) < (Int($1) ?? 0) } ?? ""
        guard let serverClock, !id.isEmpty, !serverClock.knows(host: serverHost) else { return }
        let first = lock.withLock { () -> Bool in
            defer { serverClockAsked = true }
            return !serverClockAsked
        }
        guard first, let entity = try? await client.entity(type.plural, id) else { return }
        learnServerClock(from: entity)
    }
}

/// The server's zone as one ticket's detail gives it away: REST v1 writes `openedDate` in UTC (`…Z`), and the
/// "opened" entry of the history under it, made by the same request, on the server's own clock.
func zentaoServerReading(of entity: ZenTaoEntity) -> ZenTaoServerClock.Reading? {
    guard let opened = str(entity.openedDate)?.trimmingCharacters(in: .whitespaces), opened.hasSuffix("Z"),
          let instant = ZenTaoDayParser.parse(opened),
          let wall = entity.actions.first(where: { $0.actionType == "opened" }).flatMap({ str($0.date) }),
          let seconds = ZenTaoServerClock.offset(wall: wall, instant: instant) else { return nil }
    return ZenTaoServerClock.Reading(seconds: seconds, asOf: instant)
}

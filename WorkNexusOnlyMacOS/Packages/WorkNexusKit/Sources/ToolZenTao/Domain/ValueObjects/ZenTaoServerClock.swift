import Foundation

/// The clocks ZenTao servers write their times by.
///
/// ZenTao sends most times as its own wall clock with no zone (`2026-12-28 11:12:26`). Read as the Mac's own time, a
/// server eight hours east of UTC showed every such time an hour late on a Mac seven hours east, and "just now" for
/// that whole hour. REST v1 alone writes some fields in UTC (`2026-12-28T03:12:26Z`), and that gives the server's
/// zone away: one moment written both ways (`offset(wall:instant:)`). Until a server has shown it, its times are read
/// as the Mac's, as before.
///
/// A server is taken to be one fixed distance from UTC: the one its newest moment seen showed. Where the server's
/// clocks change for summer, that is the zone it is in now, and times from across the change stay an hour off.
public final class ZenTaoServerClock: @unchecked Sendable {
    public static let shared = ZenTaoServerClock()

    /// What a server showed: its distance from UTC (seconds east), and the moment that showed it.
    public struct Reading: Equatable, Sendable {
        public var seconds: Int
        public var asOf: Date
        public init(seconds: Int, asOf: Date) { self.seconds = seconds; self.asOf = asOf }
    }

    private let lock = NSLock()
    private var readings: [String: Reading] = [:]
    /// The servers this run talks to.
    private var inUse: Set<String> = []
    private var keep: (([String: Reading]) -> Void)?
    private var current: TimeZone?

    public init() {}

    /// Starts from what earlier runs learned; `keep` is handed every later change worth writing down.
    public func restore(_ stored: [String: Reading], keep: @escaping ([String: Reading]) -> Void) {
        lock.withLock {
            readings = stored.merging(readings) { _, learned in learned }
            self.keep = keep
            settle()
        }
    }

    /// This run reads the server at `host`.
    public func use(host: String) { lock.withLock { inUse.insert(host); settle() } }

    public func knows(host: String) -> Bool { lock.withLock { readings[host] != nil } }

    /// The server at `host` wrote the moment `asOf` on a clock `seconds` east of UTC. An older moment than the one
    /// already seen says nothing about the zone the server is in now, and is left out.
    public func learn(_ seconds: Int, host: String, asOf: Date) {
        let changed: [String: Reading]? = lock.withLock {
            let old = readings[host]
            if let old, old.asOf >= asOf { return nil }
            readings[host] = Reading(seconds: seconds, asOf: asOf)
            settle()
            // The same zone seen again is written down a day later at the soonest: every ticket opened shows it.
            if let old, old.seconds == seconds, asOf.timeIntervalSince(old.asOf) < Self.day { return nil }
            return readings
        }
        if let changed { lock.withLock { keep }?(changed) }
    }

    /// The zone a ZenTao time with none is in: the one the servers in use agree on. Nil while none is known, and when
    /// two servers in use differ (a time does not say which server wrote it): the Mac's own zone then.
    public var zone: TimeZone? { lock.withLock { current } }

    private func settle() {
        let known = Set(inUse.compactMap { readings[$0]?.seconds })
        current = known.count == 1 ? known.first.flatMap { TimeZone(secondsFromGMT: $0) } : nil
    }

    /// The host a ZenTao address is served from (`https://zentao.example.com/zentao` -> `zentao.example.com`).
    public static func host(of baseUrl: String) -> String {
        (URL(string: baseUrl)?.host ?? baseUrl).lowercased()
    }

    /// How far east of UTC the server is, from one moment written both ways: `wall` on the server's own clock with no
    /// zone, `instant` as REST v1 gave it in UTC. Zones sit on quarter hours, so a pair a few seconds apart (ZenTao
    /// stamps a ticket and its first history entry one after the other) still gives the zone; nil for a pair that is
    /// not one moment, and for a wall time at midnight, which ZenTao also writes for a day with no time.
    public static func offset(wall: String, instant: Date) -> Int? {
        let text = wall.trimmingCharacters(in: .whitespaces)
        guard text.range(of: #"^\d{4}-\d\d-\d\d[ T]\d\d:\d\d:\d\d$"#, options: .regularExpression) != nil,
              !text.hasSuffix("00:00:00"), let utc = TimeZone(secondsFromGMT: 0),
              let asUTC = ZenTaoDayParser.parse(text, wallClock: utc) else { return nil }
        let raw = asUTC.timeIntervalSince(instant)
        let rounded = (raw / quarterHour).rounded() * quarterHour
        guard abs(raw - rounded) <= slack, abs(rounded) <= farthest else { return nil }
        return Int(rounded)
    }

    private static let quarterHour: TimeInterval = 900
    private static let day: TimeInterval = 86_400
    /// How far apart the two stamps of one moment may be.
    private static let slack: TimeInterval = 120
    /// UTC+14 is the farthest zone there is.
    private static let farthest: TimeInterval = 14 * 3600
}

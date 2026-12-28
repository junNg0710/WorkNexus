import Foundation

/// Keeps the zones ZenTao servers have shown (`ZenTaoServerClock`) from one run to the next, so the first list of a
/// run is already read on the right clock.
enum UserDefaultsZenTaoServerClock {
    static let key = "zentao.serverClock.readings"

    /// Hands `clock` what earlier runs learned, and writes down what it learns from now on.
    static func attach(_ clock: ZenTaoServerClock, defaults: UserDefaults = .standard) {
        let stored = (defaults.dictionary(forKey: key) ?? [:]).compactMapValues { value -> ZenTaoServerClock.Reading? in
            guard let pair = value as? [String: Any], let seconds = pair["seconds"] as? Int, let asOf = pair["asOf"] as? Double else { return nil }
            return ZenTaoServerClock.Reading(seconds: seconds, asOf: Date(timeIntervalSince1970: asOf))
        }
        clock.restore(stored) { readings in
            defaults.set(readings.mapValues { ["seconds": $0.seconds, "asOf": $0.asOf.timeIntervalSince1970] as [String: Any] }, forKey: key)
        }
    }

    /// The app's own clock, attached once.
    static let shared: ZenTaoServerClock = {
        attach(.shared)
        return .shared
    }()
}

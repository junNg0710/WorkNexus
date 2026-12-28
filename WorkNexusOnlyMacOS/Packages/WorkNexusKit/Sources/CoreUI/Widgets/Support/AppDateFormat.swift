import CoreDomain
import Foundation

/// Ported from: lib/core/util/relative_time.dart (`formatDate`) — the app-wide date format.
public enum AppDateFormat {
    /// `style` is `AppSettings.dateFormat`: "iso" (`2026-05-26`), "dmy" (`26/05/2026`) or "long" (localised
    /// `May 26, 2026`); `withTime` appends the 24h `HH:mm` and the zone it is told in (`2026-05-26 14:05 UTC+7`).
    /// `zone: false` leaves the zone out, for a narrow column whose heading names it.
    public static func format(_ date: Date, style: String = "iso", withTime: Bool = false, zone: Bool = true,
                              locale: Locale = .current, calendar: Calendar = .current) -> String {
        func fmt(_ pattern: String?, long: Bool = false) -> String {
            long ? CachedDateFormatter.string(date, template: "yMMMd", locale: locale, timeZone: calendar.timeZone, calendar: calendar)
                 : CachedDateFormatter.string(date, format: pattern ?? "yyyy-MM-dd", timeZone: calendar.timeZone, calendar: calendar)
        }
        let day: String
        switch style {
        case "dmy": day = fmt("dd/MM/yyyy")
        case "long": day = fmt(nil, long: true)
        default: day = fmt("yyyy-MM-dd")
        }
        guard withTime else { return day }
        return zone ? "\(day) \(fmt("HH:mm")) \(zoneLabel(at: date, in: calendar.timeZone))" : "\(day) \(fmt("HH:mm"))"
    }

    /// The zone a time is told in, as its distance from UTC: `UTC+7`, `UTC+5:30`, `UTC-3`, `UTC`. People in several
    /// zones read the same ticket, and a time with nothing beside it does not say whose clock it is on.
    public static func zoneLabel(at date: Date, in zone: TimeZone = .current) -> String {
        let seconds = zone.secondsFromGMT(for: date)
        guard seconds != 0 else { return "UTC" }
        let minutes = abs(seconds) / 60
        let hours = "UTC\(seconds < 0 ? "-" : "+")\(minutes / 60)"
        return minutes % 60 == 0 ? hours : hours + String(format: ":%02d", minutes % 60)
    }

    /// `HH:mm` (24-hour) → minutes since midnight; nil when not a valid time.
    public static func parseTime(_ text: String) -> (hour: Int, minute: Int)? {
        let parts = text.trimmingCharacters(in: .whitespaces).split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]), (0..<24).contains(h), (0..<60).contains(m),
              parts[1].count == 2 else { return nil }
        return (h, m)
    }

    public static func formatTime(hour: Int, minute: Int) -> String { String(format: "%02d:%02d", hour, minute) }
}

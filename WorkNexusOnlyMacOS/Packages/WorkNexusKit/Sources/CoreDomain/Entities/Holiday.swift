import Foundation

/// Not in the Flutter app. A holiday the app dresses up for: colours of its own and something falling over the window
/// (`HolidayStyle` and `HolidayEffect` in CoreUI). macOS only.
public enum Holiday: String, Codable, CaseIterable, Sendable {
    case christmas, newYear, lunarNewYear, valentine, midAutumn, halloween
}

/// When a holiday theme lets its snow, petals or lanterns go over the window: never, while the app is the one in front,
/// or for as long as the window can be seen. They cost the Mac's graphics a little for as long as they move, so by
/// default they rest while the user works in another app - on a Mac with one screen: with several, the window is
/// still looked at on its own screen, and they go on while it is seen.
public enum HolidayEffects: String, Codable, CaseIterable, Sendable {
    case off, whenActive, always
}

/// Which holiday theme the app wears: the one the calendar names, none, or one chosen whatever the date. Kept as one
/// word ("auto", "off" or the holiday's name); a word this build does not know reads as `auto`.
public enum HolidayThemeChoice: Hashable, Sendable {
    case auto, off, always(Holiday)

    public init?(rawValue: String) {
        switch rawValue {
        case "auto": self = .auto
        case "off": self = .off
        default:
            guard let holiday = Holiday(rawValue: rawValue) else { return nil }
            self = .always(holiday)
        }
    }

    public var rawValue: String {
        switch self {
        case .auto: "auto"
        case .off: "off"
        case .always(let holiday): holiday.rawValue
        }
    }

    /// Every choice, in the order a picker lists them.
    public static let all: [HolidayThemeChoice] = [.auto, .off] + Holiday.allCases.map { .always($0) }

    /// The holiday worn on `date`, read in `timeZone` (the user's own day).
    public func holiday(on date: Date, timeZone: TimeZone = .current) -> Holiday? {
        switch self {
        case .auto: HolidayCalendar.holiday(on: date, timeZone: timeZone)
        case .off: nil
        case .always(let holiday): holiday
        }
    }
}

extension HolidayThemeChoice: Codable {
    public init(from decoder: Decoder) throws {
        self = HolidayThemeChoice(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .auto
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

/// The days each holiday is worn on. A day is the user's own (their time zone). The lunar holidays are read off the
/// Chinese calendar, which the Vietnamese one follows to within a day - less than the days each of them is worn for.
public enum HolidayCalendar {
    public static func holiday(on date: Date, timeZone: TimeZone = .current) -> Holiday? {
        var lunar = Calendar(identifier: .chinese)
        lunar.timeZone = timeZone
        let moon = lunar.dateComponents([.month, .day, .isLeapMonth], from: date)
        // A leap month repeats its number: the holidays are in the month itself.
        if let month = moon.month, let day = moon.day, moon.isLeapMonth != true {
            // From the day the Kitchen Gods leave (the 23rd of the last month) through the tenth day of the year.
            if (month == 12 && day >= 23) || (month == 1 && day <= 10) { return .lunarNewYear }
            if month == 8, (13...15).contains(day) { return .midAutumn }
        }
        var solar = Calendar(identifier: .gregorian)
        solar.timeZone = timeZone
        let sun = solar.dateComponents([.month, .day], from: date)
        switch (sun.month ?? 0, sun.day ?? 0) {
        case (12, 15...26): return .christmas
        case (12, 27...31), (1, 1...2): return .newYear
        case (2, 13...14): return .valentine
        case (10, 29...31): return .halloween
        default: return nil
        }
    }
}

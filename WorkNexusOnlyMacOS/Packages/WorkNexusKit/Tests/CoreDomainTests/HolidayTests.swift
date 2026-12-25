// Not in the Flutter app: the days each holiday theme is worn on, and how the choice is kept.
import XCTest
@testable import CoreDomain

final class HolidayTests: XCTestCase {
    private let saigon = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
    private let utc = TimeZone(identifier: "UTC")!

    private func decode<T: Decodable>(_ json: String) throws -> T { try JSONDecoder().decode(T.self, from: Data(json.utf8)) }

    /// That day at `hour` in `zone` (Saigon unless said).
    private func day(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12, in zone: TimeZone? = nil) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone ?? saigon
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func holiday(_ year: Int, _ month: Int, _ d: Int) -> Holiday? {
        HolidayCalendar.holiday(on: day(year, month, d), timeZone: saigon)
    }

    func testChristmasRunsFromMidDecemberThroughBoxingDay() {
        XCTAssertNil(holiday(2026, 12, 14))
        XCTAssertEqual(holiday(2026, 12, 15), .christmas)
        XCTAssertEqual(holiday(2026, 12, 25), .christmas)
        XCTAssertEqual(holiday(2026, 12, 26), .christmas)
    }

    func testNewYearTakesOverUntilTheSecondOfJanuary() {
        XCTAssertEqual(holiday(2026, 12, 27), .newYear)
        XCTAssertEqual(holiday(2026, 12, 31), .newYear)
        XCTAssertEqual(holiday(2027, 1, 1), .newYear)
        XCTAssertEqual(holiday(2027, 1, 2), .newYear)
        XCTAssertNil(holiday(2027, 1, 3))
    }

    func testLunarNewYearRunsFromTheKitchenGodsDayThroughTheTenth() {
        // Tết 2026 is 17 February; the 23rd of the month before it is the 10th.
        XCTAssertNil(holiday(2026, 2, 9))
        XCTAssertEqual(holiday(2026, 2, 10), .lunarNewYear)
        XCTAssertEqual(holiday(2026, 2, 16), .lunarNewYear, "the eve")
        XCTAssertEqual(holiday(2026, 2, 17), .lunarNewYear, "the first day")
        XCTAssertEqual(holiday(2026, 2, 26), .lunarNewYear, "the tenth")
        XCTAssertNil(holiday(2026, 2, 27))
        // It moves with the moon: 6 February 2027, 26 January 2028, 13 February 2029.
        XCTAssertEqual(holiday(2027, 1, 30), .lunarNewYear, "the 23rd of the last month")
        XCTAssertEqual(holiday(2027, 2, 6), .lunarNewYear)
        XCTAssertEqual(holiday(2028, 1, 26), .lunarNewYear)
        XCTAssertEqual(holiday(2028, 2, 4), .lunarNewYear, "the tenth")
        XCTAssertNil(holiday(2028, 2, 5), "the eleventh")
        XCTAssertEqual(holiday(2029, 2, 13), .lunarNewYear)
    }

    func testValentinesDayGivesWayToTheLunarNewYear() {
        XCTAssertNil(holiday(2028, 2, 12))
        XCTAssertEqual(holiday(2028, 2, 13), .valentine)
        XCTAssertEqual(holiday(2028, 2, 14), .valentine)
        XCTAssertNil(holiday(2028, 2, 15))
        XCTAssertEqual(holiday(2026, 2, 14), .lunarNewYear, "the 27th of the last month")
        XCTAssertEqual(holiday(2027, 2, 14), .lunarNewYear, "the ninth day of the year")
    }

    func testMidAutumnIsTheThreeDaysUpToTheFullMoon() {
        XCTAssertNil(holiday(2026, 9, 22))
        XCTAssertEqual(holiday(2026, 9, 23), .midAutumn)
        XCTAssertEqual(holiday(2026, 9, 25), .midAutumn, "the 15th of the eighth month")
        XCTAssertNil(holiday(2026, 9, 26))
        XCTAssertEqual(holiday(2025, 10, 6), .midAutumn)
        XCTAssertEqual(holiday(2027, 9, 15), .midAutumn)
    }

    func testALeapMonthIsNotTheHoliday() {
        // 1995 had the eighth month twice: the festival is in the first of the two.
        XCTAssertEqual(holiday(1995, 9, 9), .midAutumn)
        XCTAssertNil(holiday(1995, 10, 9), "the 15th of the leap eighth month")
    }

    func testHalloweenIsTheLastThreeDaysOfOctober() {
        XCTAssertNil(holiday(2026, 10, 28))
        for d in 29...31 { XCTAssertEqual(holiday(2026, 10, d), .halloween, "\(d) October") }
        XCTAssertNil(holiday(2026, 11, 1))
    }

    func testAnOrdinaryDayHasNone() {
        for (month, d) in [(3, 10), (5, 1), (7, 20), (11, 20)] { XCTAssertNil(holiday(2026, month, d), "\(d)/\(month)") }
    }

    /// How many days of `year` each holiday is worn.
    private func days(in year: Int) -> [Holiday: Int] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = saigon
        var worn: [Holiday: Int] = [:]
        var date = day(year, 1, 1)
        while calendar.component(.year, from: date) == year {
            if let holiday = HolidayCalendar.holiday(on: date, timeZone: saigon) { worn[holiday, default: 0] += 1 }
            date = calendar.date(byAdding: .day, value: 1, to: date)!
        }
        return worn
    }

    func testEveryHolidayHasItsDaysInAYear() {
        let worn = days(in: 2028)
        XCTAssertEqual(Set(worn.keys), Set(Holiday.allCases))
        XCTAssertEqual(worn[.christmas], 12)
        XCTAssertEqual(worn[.newYear], 7, "two days in January and five in December")
        XCTAssertEqual(worn[.valentine], 2)
        XCTAssertEqual(worn[.midAutumn], 3)
        XCTAssertEqual(worn[.halloween], 3)
        // In 2026 the seventeen days round Tết take Valentine's two with them.
        XCTAssertEqual(days(in: 2026)[.lunarNewYear], 17)
        XCTAssertNil(days(in: 2026)[.valentine])
    }

    func testTheDayIsTheUsersOwn() {
        // One in the morning of 15 December in Saigon is still the 14th in London.
        let moment = day(2026, 12, 14, hour: 18, in: utc)
        XCTAssertEqual(HolidayCalendar.holiday(on: moment, timeZone: saigon), .christmas)
        XCTAssertNil(HolidayCalendar.holiday(on: moment, timeZone: utc))
    }

    func testTheChoiceFollowsTheCalendarOrGoesItsOwnWay() {
        let christmas = day(2026, 12, 25), ordinary = day(2026, 7, 20)
        XCTAssertEqual(HolidayThemeChoice.auto.holiday(on: christmas, timeZone: saigon), .christmas)
        XCTAssertNil(HolidayThemeChoice.auto.holiday(on: ordinary, timeZone: saigon))
        XCTAssertNil(HolidayThemeChoice.off.holiday(on: christmas, timeZone: saigon))
        XCTAssertEqual(HolidayThemeChoice.always(.halloween).holiday(on: christmas, timeZone: saigon), .halloween)
        XCTAssertEqual(HolidayThemeChoice.always(.lunarNewYear).holiday(on: ordinary, timeZone: saigon), .lunarNewYear)
    }

    func testEveryChoiceIsListedOnceAndKeptAsOneWord() throws {
        XCTAssertEqual(Array(HolidayThemeChoice.all.prefix(2)), [.auto, .off])
        XCTAssertEqual(Array(HolidayThemeChoice.all.dropFirst(2)), Holiday.allCases.map { .always($0) })
        for choice in HolidayThemeChoice.all {
            XCTAssertEqual(HolidayThemeChoice(rawValue: choice.rawValue), choice)
            let data = try JSONEncoder().encode([choice])
            XCTAssertEqual(String(decoding: data, as: UTF8.self), "[\"\(choice.rawValue)\"]")
            XCTAssertEqual(try JSONDecoder().decode([HolidayThemeChoice].self, from: data), [choice])
        }
        XCTAssertNil(HolidayThemeChoice(rawValue: "easter"))
        XCTAssertEqual(try decode("[\"easter\"]") as [HolidayThemeChoice], [.auto], "a holiday this build does not know follows the calendar")
    }

    func testSettingsKeepTheChoiceAndOlderOnesGetTheDefaults() throws {
        let old: AppSettings = try decode("{\"showPet\": true}")
        XCTAssertEqual(old.holidayTheme, .auto)
        XCTAssertEqual(old.holidayEffects, .whenActive)
        var s = AppSettings()
        s.holidayTheme = .always(.lunarNewYear); s.holidayEffects = .always
        let back = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(back.holidayTheme, .always(.lunarNewYear))
        XCTAssertEqual(back.holidayEffects, .always)
        s.holidayTheme = .off; s.holidayEffects = .off
        let off = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(off.holidayTheme, .off)
        XCTAssertEqual(off.holidayEffects, .off)
        // Values of a later build fall back, and the rest is kept.
        let later: AppSettings = try decode("{\"holidayTheme\": \"easter\", \"holidayEffects\": \"sometimes\", \"showPet\": false}")
        XCTAssertEqual(later.holidayTheme, .auto)
        XCTAssertEqual(later.holidayEffects, .whenActive)
        XCTAssertFalse(later.showPet)
    }
}

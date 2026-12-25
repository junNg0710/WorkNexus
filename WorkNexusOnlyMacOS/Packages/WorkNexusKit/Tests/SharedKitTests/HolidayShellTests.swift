// Not in the Flutter app: the holiday the shell dresses the theme for, and the day it goes by.
import AppKit
import CoreDomain
import CoreTools
import CoreUI
import Foundation
import SwiftUI
import XCTest
@testable import SharedKit

@MainActor
final class HolidayShellTests: XCTestCase {
    private func make() async -> ShellModel {
        let fake = FakeStore()
        let live = LiveWorkspaces([Workspace(id: "a", name: "Alpha", shortCode: "A", colorValue: 1)], [])
        let services = AppServices(tickets: fake, workspaces: live, comments: fake, activity: fake, syncStatus: SyncTests.RecordingStatus(),
                                   settings: BoardControllerTests.FakeSettings(), credentials: fake, sync: BoardControllerTests.NoopSync(),
                                   ticketDetail: BoardControllerTests.NoopSync(), adapters: FakeRegistry())
        let shell = ShellModel(services: services, registry: ToolRegistry(), workspaceStore: MemoryWorkspaceStore())
        shell.opensChatAtLaunch = false
        shell.start()
        for _ in 0..<100 where !(shell.loadedAccounts && shell.loadedWorkspaces) { try? await Task.sleep(for: .milliseconds(10)) }
        try? await Task.sleep(for: .milliseconds(20))
        return shell
    }

    /// Noon of that day where the test runs: the shell goes by the user's own calendar.
    private func day(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        Calendar.autoupdatingCurrent.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func rgb(_ color: Color) -> [Int] {
        let c = NSColor(color).usingColorSpace(.sRGB) ?? .black
        return [c.redComponent, c.greenComponent, c.blueComponent].map { Int(($0 * 255).rounded()) }
    }
    private func rgb(_ argb: UInt32) -> [Int] { [Int((argb >> 16) & 0xFF), Int((argb >> 8) & 0xFF), Int(argb & 0xFF)] }

    func testTheShellStartsOnToday() async {
        let shell = await make()
        XCTAssertTrue(Calendar.autoupdatingCurrent.isDateInToday(shell.today))
        XCTAssertEqual(shell.settings.holidayTheme, .auto)
        XCTAssertEqual(shell.holiday, HolidayCalendar.holiday(on: shell.today), "by default the calendar decides")
    }

    func testTheDayMovesOnOnlyWhenItIsAnotherDay() async {
        let shell = await make()
        let halloween = day(2026, 10, 30)
        shell.noteDay(halloween)
        XCTAssertEqual(shell.today, halloween)
        XCTAssertEqual(shell.holiday, .halloween)
        // Coming back to the app the same evening changes nothing: the window is not drawn again for it.
        shell.noteDay(day(2026, 10, 30, hour: 22))
        XCTAssertEqual(shell.today, halloween)
        shell.noteDay(day(2026, 11, 1, hour: 0))
        XCTAssertEqual(shell.today, day(2026, 11, 1, hour: 0))
        XCTAssertNil(shell.holiday, "the holiday is over at midnight")
    }

    func testTheChoiceInTheSettingsGoesBeforeTheCalendar() async {
        let shell = await make()
        shell.noteDay(day(2026, 12, 25))
        XCTAssertEqual(shell.holiday, .christmas)
        shell.updateSettings { $0.holidayTheme = .off }
        XCTAssertNil(shell.holiday)
        shell.updateSettings { $0.holidayTheme = .always(.lunarNewYear) }
        XCTAssertEqual(shell.holiday, .lunarNewYear)
        shell.noteDay(day(2026, 7, 20))
        XCTAssertEqual(shell.holiday, .lunarNewYear, "whatever the date")
        shell.updateSettings { $0.holidayTheme = .auto }
        XCTAssertNil(shell.holiday, "an ordinary day")
    }

    func testTheThemeWearsTheHolidayAndGivesTheAccentBackAfterIt() async {
        let shell = await make()
        shell.updateSettings { $0.variant = .light; $0.themeFollowsSystem = false; $0.accentColorValue = 0xFF16A34A }
        shell.noteDay(day(2026, 12, 25))
        let worn = shell.theme(systemIsDark: false)
        XCTAssertEqual(worn.holiday, .christmas)
        XCTAssertEqual(rgb(worn.colors.accent), rgb(HolidayStyle.of(.christmas).accentLight))
        XCTAssertNotNil(worn.holidayGlow)
        XCTAssertEqual(shell.settings.holidayEffects, .whenActive)
        XCTAssertEqual(shell.settings.accentColorValue, 0xFF16A34A, "the user's own colour is not touched")
        shell.noteDay(day(2027, 1, 3))
        let after = shell.theme(systemIsDark: false)
        XCTAssertNil(after.holiday)
        XCTAssertEqual(rgb(after.colors.accent), rgb(0xFF16A34A))
        XCTAssertNil(after.holidayGlow)
    }

    func testTurningTheEffectsOffKeepsTheHolidaysColours() async {
        let shell = await make()
        shell.noteDay(day(2026, 12, 25))
        let before = shell.theme(systemIsDark: true)
        shell.updateSettings { $0.holidayEffects = .off }
        XCTAssertEqual(shell.settings.holidayEffects, .off)
        let after = shell.theme(systemIsDark: true)
        XCTAssertEqual(after.holiday, .christmas, "the colours stay without the snow")
        XCTAssertEqual(rgb(after.colors.accent), rgb(before.colors.accent))
        shell.updateSettings { $0.holidayEffects = .always }
        XCTAssertEqual(shell.settings.holidayEffects, .always)
    }
}

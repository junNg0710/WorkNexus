import XCTest
@testable import CoreDomain

final class AppShortcutsTests: XCTestCase {
    private func keys(_ code: Int, _ label: String, _ mods: KeyShortcut.Modifiers = .command) -> KeyShortcut {
        KeyShortcut(keyCode: code, label: label, modifiers: mods)
    }

    func testEachCommandHasTheKeysItAlwaysHad() {
        let s = AppShortcuts()
        XCTAssertEqual(s.keys(.search)?.display, "⌘K")
        XCTAssertEqual(s.keys(.privacyMode)?.display, "⇧⌘H")
        XCTAssertEqual(s.keys(.tabPrevious)?.display, "⇧⌘[")
        XCTAssertEqual(s.resolved.count, AppShortcutAction.allCases.count)
        // No two commands that work in the same place share their keys out of the box.
        let clash = FindShortcutClash()
        for a in AppShortcutAction.allCases {
            XCTAssertNil(clash(a.defaultKeys, for: .action(a), actions: s.resolved, places: [:], placeOrder: []), a.rawValue)
        }
    }

    func testAChoiceReplacesTheKeysAndCanBeTakenBack() {
        var s = AppShortcuts()
        s.assign(keys(5, "G"), to: .search)
        XCTAssertEqual(s.keys(.search)?.display, "⌘G")
        s.assign(nil, to: .search)
        XCTAssertNil(s.keys(.search))
        XCTAssertNil(s.resolved[.search])
        s.assign(AppShortcutAction.search.defaultKeys, to: .search)
        XCTAssertEqual(s, AppShortcuts(), "its own keys again are no choice at all")
    }

    func testOldSettingsWithoutChoicesDecode() throws {
        let s = try JSONDecoder().decode(AppShortcuts.self, from: Data("{}".utf8))
        XCTAssertEqual(s, AppShortcuts())
        let settings = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertEqual(settings.appShortcuts, AppShortcuts())
    }

    func testAClashNamesWhatTheKeysAlreadyBelongTo() {
        let clash = FindShortcutClash()
        var s = AppShortcuts()
        let places = ["chat": KeyShortcut.byPosition(2)!, "bugs": keys(5, "G")]
        let order = ["chat", "bugs"]
        // With another command of the app.
        XCTAssertEqual(clash(keys(40, "K"), for: .action(.refresh), actions: s.resolved, places: places, placeOrder: order), .action(.search))
        // With a place of the rail, both ways.
        XCTAssertEqual(clash(KeyShortcut.byPosition(2)!, for: .action(.search), actions: s.resolved, places: places, placeOrder: order), .place("chat"))
        XCTAssertEqual(clash(keys(3, "F"), for: .place("bugs"), actions: s.resolved, places: places, placeOrder: order), .action(.find))
        XCTAssertEqual(clash(keys(5, "G"), for: .place("chat"), actions: s.resolved, places: places, placeOrder: order), .place("bugs"))
        // Its own keys are no clash.
        XCTAssertNil(clash(keys(40, "K"), for: .action(.search), actions: s.resolved, places: places, placeOrder: order))
        // A mini app's keys clash only with a mini app's: ⌘R reloads the page there and refreshes the board elsewhere.
        XCTAssertNil(clash(keys(15, "R"), for: .action(.pageReload), actions: s.resolved, places: places, placeOrder: order))
        XCTAssertEqual(clash(keys(17, "T"), for: .action(.pageReload), actions: s.resolved, places: places, placeOrder: order), .action(.tabNew))
        XCTAssertNil(clash(KeyShortcut.byPosition(2)!, for: .action(.tabNew), actions: s.resolved, places: places, placeOrder: order))
        // Keys given up are free for another.
        s.assign(nil, to: .search)
        XCTAssertNil(clash(keys(40, "K"), for: .action(.refresh), actions: s.resolved, places: places, placeOrder: order))
    }
}

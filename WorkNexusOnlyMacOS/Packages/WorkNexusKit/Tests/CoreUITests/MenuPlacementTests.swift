@testable import CoreUI
import XCTest

/// A menu stays whole on its button's screen, shadow and all, so AppKit never has to move it.
final class MenuPlacementTests: XCTestCase {
    // The left-hand screen of two side by side, as on the Mac where the menu flew off.
    private let left = CGRect(x: -1920, y: -98, width: 1920, height: 1080)
    private let menu = CGSize(width: 134, height: 130)

    func testWithRoomTheMenuOpensRightUnderTheButton() {
        let button = CGRect(x: -1000, y: 600, width: 120, height: 28)
        let p = MenuPlacement.topLeft(size: menu, under: button, gap: 4, screen: left, visible: left)
        XCTAssertEqual(p, CGPoint(x: -1000, y: 596))
    }

    func testAButtonByTheEdgeOfTheScreenGetsItsMenuPushedInShadowAndAll() {
        // The language button near the right edge of a window on the left-hand screen.
        let button = CGRect(x: -140, y: 600, width: 112, height: 28)
        let p = MenuPlacement.topLeft(size: menu, under: button, gap: 4, screen: left, visible: left)
        XCTAssertEqual(p.x + menu.width + MenuPlacement.shadow, 0, "the shadow ends at the screen's edge, not past it")
        XCTAssertEqual(p.y, 596)
    }

    func testWithNoRoomBelowTheMenuOpensOverTheButton() {
        let button = CGRect(x: -1000, y: -50, width: 120, height: 28)
        let p = MenuPlacement.topLeft(size: menu, under: button, gap: 4, screen: left, visible: left)
        XCTAssertEqual(p.y, button.maxY + 4 + menu.height)
    }

    func testAMenuTooBigForTheScreenIsLeftWhereItWas() {
        let tiny = CGRect(x: 0, y: 0, width: 200, height: 200)
        let button = CGRect(x: 20, y: 100, width: 50, height: 20)
        XCTAssertEqual(MenuPlacement.topLeft(size: menu, under: button, gap: 4, screen: tiny, visible: tiny), CGPoint(x: 20, y: 96))
    }
}

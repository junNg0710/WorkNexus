import AppKit
import XCTest
@testable import CoreUI

/// The hand over a link of selectable text is set again at the end of every pass of the run loop, since SwiftUI puts
/// the text's I-beam back after the hover handler ran.
@MainActor
final class LinkCursorHoldTests: XCTestCase {
    private final class World { var mouse = NSPoint(x: 100, y: 100); var active = true; var shown = 0 }

    private func hold(_ world: World) -> LinkCursorHold {
        LinkCursorHold(mouse: { world.mouse }, isActive: { world.active }, show: { world.shown += 1 })
    }

    func testTheHandIsSetAgainAtEveryPassWhileOnALink() {
        let world = World(), held = hold(world), text = UUID()
        held.pass()
        XCTAssertEqual(world.shown, 0, "nothing on a link")
        held.hold(for: text)
        XCTAssertEqual(world.shown, 1, "at once")
        held.pass(); held.pass()
        XCTAssertEqual(world.shown, 3)
        held.release(text)
        held.pass()
        XCTAssertEqual(world.shown, 3)
        XCTAssertFalse(held.isHolding)
    }

    func testItKnowsTheLinkThePointerIsOnWhileItHolds() {
        let world = World(), held = hold(world), text = UUID(), url = URL(string: "https://example.com/a")!
        XCTAssertNil(held.link)
        held.hold(for: text, link: url)
        XCTAssertEqual(held.link, url)
        held.release(text)
        XCTAssertNil(held.link, "off the link")
        held.hold(for: text, link: url)
        world.mouse = NSPoint(x: 400, y: 400)
        held.pass()
        XCTAssertNil(held.link, "the pointer went far without the text saying so")
    }

    func testTheRunLoopItselfSetsItAgain() {
        let world = World(), held = hold(world), text = UUID()
        held.hold(for: text)
        defer { held.release(text) }
        let before = world.shown
        // Something to wake the run loop for, as an event or SwiftUI's update does.
        for _ in 0..<3 { DispatchQueue.main.async {}; RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.02)) }
        XCTAssertGreaterThan(world.shown, before)
    }

    func testAnotherTextTakingOverIsNotEndedByTheFirstLeaving() {
        let world = World(), held = hold(world), first = UUID(), second = UUID()
        held.hold(for: first)
        held.hold(for: second)
        held.release(first)
        XCTAssertTrue(held.isHolding, "the pointer went from one text's link onto another's")
        held.release(second)
        XCTAssertFalse(held.isHolding)
    }

    func testAPointerGoneFarWithNoWordFromTheTextEndsIt() {
        let world = World(), held = hold(world)
        held.hold(for: UUID())
        world.mouse.x += LinkCursorHold.reach
        held.pass()
        XCTAssertEqual(world.shown, 2, "along the link: still held")
        world.mouse.y -= LinkCursorHold.reach + 1
        held.pass()
        XCTAssertEqual(world.shown, 2)
        XCTAssertFalse(held.isHolding, "a place hidden under the pointer never says it left")
    }

    func testNothingIsSetWhileTheAppIsBehindAnother() {
        let world = World(), held = hold(world), text = UUID()
        held.hold(for: text)
        world.active = false
        held.pass()
        XCTAssertEqual(world.shown, 1)
        world.active = true
        held.pass()
        XCTAssertEqual(world.shown, 2, "and again once it is back in front")
        held.release(text)
    }

    /// It runs at every pass of the run loop while the pointer rests on a link: it has to cost next to nothing.
    func testSettingTheHandIsCheap() {
        let began = CFAbsoluteTimeGetCurrent()
        for _ in 0..<1000 { NSCursor.pointingHand.set() }
        let each = (CFAbsoluteTimeGetCurrent() - began) * 1_000_000 / 1000
        print("LINKCURSOR set costs \(each) us")
        XCTAssertLessThan(each, 100, "microseconds a call")
    }
}

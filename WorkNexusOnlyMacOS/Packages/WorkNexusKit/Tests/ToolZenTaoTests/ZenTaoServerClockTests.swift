import CoreDomain
import XCTest
@testable import ToolZenTao

/// ZenTao writes most times on its own clock with no zone. The server's zone is learned from one moment it wrote
/// both ways, and its times are then read (and sent) on that clock, whatever zone the Mac is in.
final class ZenTaoServerClockTests: XCTestCase {
    private let east8 = TimeZone(secondsFromGMT: 8 * 3600)!
    private func utc(_ text: String) -> Date { ISO8601DateFormatter().date(from: text)! }
    private var seen: Date { utc("2026-12-28T03:12:26Z") }

    // MARK: The zone, from one moment written both ways

    func testTheZoneIsTheGapBetweenTheServersClockAndUTC() {
        XCTAssertEqual(ZenTaoServerClock.offset(wall: "2026-12-28 11:12:26", instant: utc("2026-12-28T03:12:26Z")), 8 * 3600)
        XCTAssertEqual(ZenTaoServerClock.offset(wall: "2026-12-28T03:12:26", instant: utc("2026-12-28T03:12:26Z")), 0)
        XCTAssertEqual(ZenTaoServerClock.offset(wall: "2026-12-27 22:12:26", instant: utc("2026-12-28T03:12:26Z")), -5 * 3600)
        XCTAssertEqual(ZenTaoServerClock.offset(wall: "2026-12-28 08:42:26", instant: utc("2026-12-28T03:12:26Z")), 5 * 3600 + 1800,
                       "a zone on the half hour")
    }

    func testTwoStampsAFewSecondsApartStillGiveTheZone() {
        XCTAssertEqual(ZenTaoServerClock.offset(wall: "2026-12-28 11:12:27", instant: utc("2026-12-28T03:12:26Z")), 8 * 3600)
        XCTAssertEqual(ZenTaoServerClock.offset(wall: "2026-12-28 11:11:40", instant: utc("2026-12-28T03:12:26Z")), 8 * 3600)
    }

    func testAPairThatIsNotOneMomentGivesNoZone() {
        XCTAssertNil(ZenTaoServerClock.offset(wall: "2026-12-28 11:32:26", instant: utc("2026-12-28T03:12:26Z")), "twenty minutes on")
        XCTAssertNil(ZenTaoServerClock.offset(wall: "2026-12-29 11:12:26", instant: utc("2026-12-28T03:12:26Z")), "a day on: no zone is that far")
        XCTAssertNil(ZenTaoServerClock.offset(wall: "2026-12-28 00:00:00", instant: utc("2026-12-27T16:00:00Z")), "midnight may be a day with no time")
        XCTAssertNil(ZenTaoServerClock.offset(wall: "2026-12-28T11:12:26Z", instant: utc("2026-12-28T03:12:26Z")), "a time that names its zone is not a wall clock")
        XCTAssertNil(ZenTaoServerClock.offset(wall: "2026-12-28", instant: utc("2026-12-28T03:12:26Z")))
    }

    func testATicketsDetailGivesTheZoneAway() {
        let detail = ZenTaoEntity(json: [
            "id": 8408, "openedDate": "2026-12-28T03:12:26Z",
            "actions": [["id": 2, "action": "assigned", "date": "2026-12-28 11:23:30"],
                        ["id": 1, "action": "opened", "date": "2026-12-28 11:12:26"]]])
        XCTAssertEqual(zentaoServerReading(of: detail), .init(seconds: 8 * 3600, asOf: utc("2026-12-28T03:12:26Z")))

        let classic = ZenTaoEntity(json: ["id": 8408, "openedDate": "2026-12-28 11:12:26",
                                          "actions": [["id": 1, "action": "opened", "date": "2026-12-28 11:12:26"]]])
        XCTAssertNil(zentaoServerReading(of: classic), "both on the server's clock: nothing to compare")
        let noHistory = ZenTaoEntity(json: ["id": 8408, "openedDate": "2026-12-28T03:12:26Z",
                                            "actions": [["id": 2, "action": "edited", "date": "2026-12-28 11:12:26"]]])
        XCTAssertNil(zentaoServerReading(of: noHistory), "only the entry made with the ticket is the same moment")
    }

    // MARK: Which zone a time with none is read in

    func testAServersZoneIsUsedOnceItIsKnownAndInUse() {
        let clock = ZenTaoServerClock()
        XCTAssertNil(clock.zone)
        clock.learn(8 * 3600, host: "zentao.example.com", asOf: seen)
        XCTAssertTrue(clock.knows(host: "zentao.example.com"))
        XCTAssertNil(clock.zone, "known, but this run does not read that server")
        clock.use(host: "zentao.example.com")
        XCTAssertEqual(clock.zone?.secondsFromGMT(), 8 * 3600)
    }

    func testTwoServersInDifferentZonesLeaveTheMacsOwn() {
        let clock = ZenTaoServerClock()
        clock.use(host: "a.example.com"); clock.use(host: "b.example.com")
        clock.learn(8 * 3600, host: "a.example.com", asOf: seen)
        XCTAssertEqual(clock.zone?.secondsFromGMT(), 8 * 3600, "the other has not shown its zone yet")
        clock.learn(7 * 3600, host: "b.example.com", asOf: seen)
        XCTAssertNil(clock.zone, "a time does not say which server wrote it")
        clock.learn(8 * 3600, host: "b.example.com", asOf: seen.addingTimeInterval(60))
        XCTAssertEqual(clock.zone?.secondsFromGMT(), 8 * 3600)
    }

    /// A server whose clocks change for summer: an old ticket shows the zone it was in then, not the one it is in now.
    func testTheNewestMomentSeenTellsTheZone() {
        let clock = ZenTaoServerClock()
        clock.use(host: "zentao.example.com")
        clock.learn(3600, host: "zentao.example.com", asOf: utc("2026-12-20T09:00:00Z"))
        clock.learn(7200, host: "zentao.example.com", asOf: utc("2026-07-01T09:00:00Z"))
        XCTAssertEqual(clock.zone?.secondsFromGMT(), 3600, "last summer's ticket, opened after this winter's")
        clock.learn(7200, host: "zentao.example.com", asOf: utc("2027-04-02T09:00:00Z"))
        XCTAssertEqual(clock.zone?.secondsFromGMT(), 7200, "the clocks have changed")
    }

    func testWhatWasLearnedIsKeptForTheNextRun() {
        var kept: [[String: ZenTaoServerClock.Reading]] = []
        let old = ZenTaoServerClock.Reading(seconds: 3600, asOf: seen)
        let clock = ZenTaoServerClock()
        clock.restore(["old.example.com": old]) { kept.append($0) }
        XCTAssertTrue(clock.knows(host: "old.example.com"))
        clock.learn(8 * 3600, host: "zentao.example.com", asOf: seen)
        clock.learn(8 * 3600, host: "zentao.example.com", asOf: seen.addingTimeInterval(3600))
        XCTAssertEqual(kept, [["old.example.com": old, "zentao.example.com": .init(seconds: 8 * 3600, asOf: seen)]],
                       "written once: the same zone an hour later is nothing new")
        clock.learn(8 * 3600, host: "zentao.example.com", asOf: seen.addingTimeInterval(2 * 86_400))
        XCTAssertEqual(kept.count, 2, "days later it is, so that the next run knows how fresh the zone is")

        let defaults = UserDefaults(suiteName: "ZenTaoServerClockTests-\(UUID().uuidString)")!
        let first = ZenTaoServerClock()
        UserDefaultsZenTaoServerClock.attach(first, defaults: defaults)
        first.learn(8 * 3600, host: "zentao.example.com", asOf: seen)
        let next = ZenTaoServerClock()
        UserDefaultsZenTaoServerClock.attach(next, defaults: defaults)
        next.use(host: "zentao.example.com")
        XCTAssertEqual(next.zone?.secondsFromGMT(), 8 * 3600)
        next.learn(7 * 3600, host: "zentao.example.com", asOf: seen.addingTimeInterval(-60))
        XCTAssertEqual(next.zone?.secondsFromGMT(), 8 * 3600, "the moment that showed it is kept too")
    }

    func testTheHostOfAnAddress() {
        XCTAssertEqual(ZenTaoServerClock.host(of: "https://ZenTao.Example.com/zentao"), "zentao.example.com")
        XCTAssertEqual(ZenTaoServerClock.host(of: "http://10.0.0.5:8080"), "10.0.0.5")
    }

    // MARK: Reading and writing on the server's clock

    func testATimeWithNoZoneIsReadOnTheServersClock() {
        XCTAssertEqual(ZenTaoDayParser.parse("2026-12-28 11:12:26", wallClock: east8), utc("2026-12-28T03:12:26Z"))
        XCTAssertEqual(ZenTaoDayParser.parse("2026-12-28T11:12", wallClock: east8), utc("2026-12-28T03:12:00Z"))
        XCTAssertEqual(ZenTaoDayParser.parse("2026-12-28T03:12:26Z", wallClock: east8), utc("2026-12-28T03:12:26Z"), "a time that names its zone keeps it")
        XCTAssertEqual(ZenTaoDayParser.parse("2026-12-28 11:12:26+09:00", wallClock: east8), utc("2026-12-28T02:12:26Z"))
    }

    func testADayAloneStaysADayOfTheMacsCalendar() {
        let here = ZenTaoDayParser.parse("2026-12-30", wallClock: .current)
        XCTAssertEqual(ZenTaoDayParser.parse("2026-12-30", wallClock: east8), here)
        XCTAssertEqual(ZenTaoDayParser.parse("2026-12-30 00:00:00", wallClock: east8), here, "midnight is how ZenTao writes a day")
        XCTAssertEqual(Calendar.current.component(.day, from: try XCTUnwrap(here)), 30)
    }

    func testTimesAreSentOnTheServersClock() {
        let moment = utc("2026-12-28T16:30:05Z")
        XCTAssertEqual(zentaoDateTime(moment, wallClock: east8), "2026-12-29 00:30:05")
        XCTAssertEqual(zentaoDateTime(moment, wallClock: TimeZone(secondsFromGMT: 7 * 3600)!), "2026-12-28 23:30:05")
        XCTAssertEqual(zentaoToday(moment, wallClock: east8), "2026-12-29", "the server is already in tomorrow")
        XCTAssertEqual(ZenTaoDayParser.parse(zentaoDateTime(moment, wallClock: east8), wallClock: east8), moment, "and read back as sent")
    }

    // MARK: Learning from the server

    private func server(detail: [String: Any]) -> StubServer {
        StubServer { req in
            .tokenOr(req) {
                if req.path.hasSuffix("/api.php/v1/user") {
                    return .json(["profile": ["account": "me"],
                                  "bug": ["total": 2, "bugs": [["id": 8301, "title": "Older", "status": "active"],
                                                                ["id": 8408, "title": "Cover", "status": "active",
                                                                 "lastEditedDate": "2026-12-28 11:23:30"]]],
                                  "task": ["total": 0, "tasks": []]])
                }
                return req.path.hasSuffix("/bugs/8408") ? .json(detail) : .json([:])
            }
        }
    }
    private let shown: [String: Any] = ["id": 8408, "title": "Cover", "openedDate": "2026-12-28T03:12:26Z",
                                        "actions": [["id": 1, "action": "opened", "date": "2026-12-28 11:12:26"]]]

    func testOpeningATicketTeachesTheServersZone() async throws {
        let clock = ZenTaoServerClock()
        let stub = server(detail: shown)
        let adapter = ZenTaoProviderAdapter(accountId: "zt", client: makeClient(stub), serverClock: clock)
        _ = await adapter.listActivity(bugTicket(key: "8408")).unwrap()
        clock.use(host: "zentao.example.com")
        XCTAssertEqual(clock.zone?.secondsFromGMT(), 8 * 3600)
    }

    func testTheFirstListAsksOnceForAZoneNotKnownYet() async throws {
        let clock = ZenTaoServerClock()
        let stub = server(detail: shown)
        let adapter = ZenTaoProviderAdapter(accountId: "zt", client: makeClient(stub), serverClock: clock)
        _ = await adapter.listAssignedTickets(sinceCursor: nil).unwrap()
        XCTAssertTrue(clock.knows(host: "zentao.example.com"))
        _ = await adapter.listAssignedTickets(sinceCursor: nil).unwrap()
        XCTAssertEqual(stub.requests.filter { $0.path.hasSuffix("/bugs/8408") }.count, 1, "known now: not asked again")
        XCTAssertTrue(stub.requests.filter { $0.path.hasSuffix("/bugs/8301") }.isEmpty, "the newest ticket is the one asked for")
    }

    func testAServerThatNeverShowsItsZoneIsAskedOnceARun() async throws {
        let clock = ZenTaoServerClock()
        let stub = server(detail: ["id": 8408, "title": "Cover", "openedDate": "2026-12-28 11:12:26"])
        let adapter = ZenTaoProviderAdapter(accountId: "zt", client: makeClient(stub), serverClock: clock)
        _ = await adapter.listAssignedTickets(sinceCursor: nil).unwrap()
        _ = await adapter.listAssignedTickets(sinceCursor: nil).unwrap()
        XCTAssertFalse(clock.knows(host: "zentao.example.com"))
        XCTAssertEqual(stub.requests.filter { $0.path.hasSuffix("/bugs/8408") }.count, 1)
    }

    func testAnAdapterWithNoClockAsksNothing() async throws {
        let stub = server(detail: shown)
        _ = await makeAdapter(stub).listAssignedTickets(sinceCursor: nil).unwrap()
        XCTAssertTrue(stub.requests.filter { $0.path.hasSuffix("/bugs/8408") }.isEmpty)
    }
}

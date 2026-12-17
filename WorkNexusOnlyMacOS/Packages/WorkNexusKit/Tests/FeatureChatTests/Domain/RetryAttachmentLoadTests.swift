import CoreDomain
import Foundation
import XCTest
@testable import FeatureChat

/// What a load answers, try after try, and the waits asked for in between.
private final class Script: @unchecked Sendable {
    private let lock = NSLock()
    private var answers: [Outcome<Data>]
    private(set) var tries = 0
    private(set) var waits: [Double] = []
    private(set) var reported: [String] = []
    init(_ answers: [Outcome<Data>]) { self.answers = answers }

    func load() -> Outcome<Data> {
        lock.withLock { tries += 1; return answers.count > 1 ? answers.removeFirst() : answers[0] }
    }
    func waited(_ seconds: Double) { lock.withLock { waits.append(seconds) } }
    func report(_ failure: Failure, _ retryIn: Double?) { lock.withLock { reported.append("\(failure.message)|\(retryIn.map { String(Int($0)) } ?? "-")") } }
}

/// A picture that did not load at first is asked for again: it used to stay a broken-image glyph.
final class RetryAttachmentLoadTests: XCTestCase {
    private func run(_ script: Script) async -> Outcome<Data> {
        await RetryAttachmentLoad(sleep: { script.waited($0) })({ script.load() }, onFailure: { script.report($0, $1) })
    }

    func testAPictureThatLoadsIsNotAskedForTwice() async throws {
        let script = Script([.success(Data([1]))])
        let bytes = try await run(script).get()
        XCTAssertEqual(bytes, Data([1]))
        XCTAssertEqual(script.tries, 1)
        XCTAssertTrue(script.waits.isEmpty); XCTAssertTrue(script.reported.isEmpty)
    }

    func testAFailedLoadIsTriedAgainUntilItComes() async throws {
        let script = Script([.failure(.network("Chat is offline")), .failure(.network("Attachment download failed")), .success(Data([7]))])
        let bytes = try await run(script).get()
        XCTAssertEqual(bytes, Data([7]))
        XCTAssertEqual(script.tries, 3)
        XCTAssertEqual(script.waits, [2, 5])
        XCTAssertEqual(script.reported, ["Chat is offline|2", "Attachment download failed|5"])
    }

    func testItGivesUpAfterTheLastWait() async {
        let script = Script([.failure(.network("down"))])
        guard case .failure(.network("down")) = await run(script) else { return XCTFail("expected the last failure") }
        XCTAssertEqual(script.waits, RetryAttachmentLoad.waits)
        XCTAssertEqual(script.tries, RetryAttachmentLoad.waits.count + 1)
        XCTAssertEqual(script.reported.last, "down|-")
    }

    func testAFailureAskingAgainCannotMendEndsItAtOnce() async {
        for failure in [Failure.parse("Broken inline image"), .cancelled("Download cancelled"), .validation("no")] {
            let script = Script([.failure(failure)])
            guard case .failure = await run(script) else { return XCTFail("expected a failure") }
            XCTAssertEqual(script.tries, 1, failure.message)
            XCTAssertTrue(script.waits.isEmpty)
        }
        // A file the server does not have may not be stored yet: asked for twice more, not six times.
        let missing = Script([.failure(.notFound("Attachment not found"))])
        guard case .failure(.notFound) = await run(missing) else { return XCTFail("expected not found") }
        XCTAssertEqual(missing.waits, [2, 5])
        XCTAssertEqual(missing.tries, 3)
    }

    func testARowThatLeftTheScreenStopsAskingAndFailedNothing() async {
        let script = Script([.failure(.network("down"))])
        let task = Task { await RetryAttachmentLoad(sleep: { _ in try? await Task.sleep(for: .seconds(30)) })({ script.load() }) }
        try? await Task.sleep(for: .milliseconds(50))
        task.cancel()
        guard case .failure(.cancelled) = await task.value else { return XCTFail("expected cancelled") }
        XCTAssertEqual(script.tries, 1)
    }

    func testTheWaitsGrow() {
        let retry = RetryAttachmentLoad()
        XCTAssertEqual((0..<7).map { retry.wait(attempt: $0, after: .network("x")) }, [2, 5, 10, 20, 40, 60, nil])
        XCTAssertNil(retry.wait(attempt: -1, after: .network("x")))
        XCTAssertEqual(retry.wait(attempt: 0, after: .storage("x")), 2)
    }
}

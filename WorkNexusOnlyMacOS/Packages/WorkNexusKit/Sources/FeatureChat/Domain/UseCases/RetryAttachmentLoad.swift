import CoreDomain
import Foundation

/// Loads an attachment's bytes for a message on screen, and tries again when that fails: a picture asked for while the
/// chat was reconnecting, or whose download dropped half way (a 7 MB screenshot has no preview to fall back on), used
/// to stay a broken-image glyph for as long as the row lived, though opening it showed it. The waits grow, some two
/// minutes in all; a failure that asking again cannot mend ends it at once. Not in the Flutter app.
public struct RetryAttachmentLoad: Sendable {
    /// Seconds waited before each new try.
    public static let waits: [Double] = [2, 5, 10, 20, 40, 60]
    /// A file the server says it does not have is asked for this many more times (it may not be stored yet), not all six.
    public static let triesForMissing = 2

    private let sleep: @Sendable (Double) async -> Void

    /// - Parameter sleep: waits that many seconds, or less when the task is cancelled (tests wait for nothing).
    public init(sleep: @escaping @Sendable (Double) async -> Void = { try? await Task.sleep(for: .seconds($0)) }) { self.sleep = sleep }

    /// How long to wait before trying again after failure number `attempt` (0 is the first); nil to stop.
    public func wait(attempt: Int, after failure: Failure) -> Double? {
        guard attempt >= 0, attempt < Self.waits.count else { return nil }
        switch failure {
        case .cancelled, .parse, .validation, .untrustedCertificate: return nil
        case .notFound: return attempt < Self.triesForMissing ? Self.waits[attempt] : nil
        default: return Self.waits[attempt]
        }
    }

    /// The bytes `load` gives, asked for again after a failure until it succeeds or there is no point. A cancelled task
    /// ends as `.cancelled`: the row left the screen, nothing failed.
    /// - Parameter onFailure: each failure, with the seconds until the next try (nil: the last one).
    public func callAsFunction(_ load: @Sendable () async -> Outcome<Data>,
                               onFailure: (@Sendable (_ failure: Failure, _ retryIn: Double?) -> Void)? = nil) async -> Outcome<Data> {
        var attempt = 0
        while true {
            let failure: Failure
            switch await load() {
            case .success(let bytes): return .success(bytes)
            case .failure(let f): failure = f
            }
            if Task.isCancelled { return .failure(.cancelled("No longer shown")) }
            let wait = wait(attempt: attempt, after: failure)
            onFailure?(failure, wait)
            guard let wait else { return .failure(failure) }
            await sleep(wait)
            if Task.isCancelled { return .failure(.cancelled("No longer shown")) }
            attempt += 1
        }
    }
}

import Foundation
import Security

/// Not in the Flutter app.
/// The system's own answer on a server's certificate, asked away from the main thread. The check can wait on the trust
/// daemon and on the network (revocation, a missing intermediate), and a page asks it for every server it calls: on the
/// main thread that held the whole window still.
enum SystemTrust {
    private static let queue = DispatchQueue(label: "com.worknexus.miniapps.trust", qos: .userInitiated, attributes: .concurrent)

    /// Whether the system trusts `trust`. `evaluate` is the check itself, a double in tests.
    static func accepts(_ trust: SecTrust, evaluate: @escaping @Sendable (SecTrust) -> Bool = { SecTrustEvaluateWithError($0, nil) }) async -> Bool {
        await withCheckedContinuation { done in
            queue.async { done.resume(returning: evaluate(trust)) }
        }
    }
}

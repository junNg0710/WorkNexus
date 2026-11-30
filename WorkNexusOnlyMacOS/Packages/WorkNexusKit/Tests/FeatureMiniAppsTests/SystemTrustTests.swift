import Security
import XCTest
@testable import FeatureMiniApps

/// Not in the Flutter app: the system's answer on a mini app server's certificate.
final class SystemTrustTests: XCTestCase {
    /// A self-signed certificate for "self-signed.test", made for this test.
    private static let selfSigned = "MIIBbTCCARKgAwIBAgIUOEsBnrPvT7s3RDfcyuo/pIHTkd0wCgYIKoZIzj0EAwIwGzEZMBcGA1UEAwwQc2VsZi1zaWduZWQudGVzdDAgFw0yNjExMzAwMzU2MzBaGA8yMTI2MTEwNjAzNTYzMFowGzEZMBcGA1UEAwwQc2VsZi1zaWduZWQudGVzdDBZMBMGByqGSM49AgEGCCqGSM49AwEHA0IABEy+dl8Z+xS6lQLO9ZlYMhSBwq7dUr1aPbs1cy38WSCEiTjD13xCc9Z0O64TjJzaP+0u1j0oHnJRS3Le7GvzlhSjMjAwMB0GA1UdDgQWBBSf2GWc0Cv3nftQRmu/6pkdid6sxDAPBgNVHRMBAf8EBTADAQH/MAoGCCqGSM49BAMCA0kAMEYCIQDTI9rLVesQ5G5wofOe+B2vCy7LU9ulAOZxL1TeUy6I2wIhANi7/2+6Ag0N4iyq27j4DAFcF8UFHqE/jMUCYSP/NZBT"

    private func trust() throws -> SecTrust {
        let der = try XCTUnwrap(Data(base64Encoded: Self.selfSigned))
        let certificate = try XCTUnwrap(SecCertificateCreateWithData(nil, der as CFData))
        var trust: SecTrust?
        XCTAssertEqual(SecTrustCreateWithCertificates(certificate, SecPolicyCreateSSL(true, "self-signed.test" as CFString), &trust), errSecSuccess)
        return try XCTUnwrap(trust)
    }

    /// The check runs away from the main thread, which a slow one would hold still, and its answer comes back.
    @MainActor
    func testTheCheckRunsOffTheMainThread() async throws {
        let trust = try trust()
        let onMain = Locked<[Bool]>([])
        let yes = await SystemTrust.accepts(trust) { _ in onMain.withLock { $0.append(Thread.isMainThread) }; return true }
        let no = await SystemTrust.accepts(trust) { _ in onMain.withLock { $0.append(Thread.isMainThread) }; return false }
        XCTAssertTrue(yes); XCTAssertFalse(no)
        XCTAssertEqual(onMain.withLock { $0 }, [false, false])
    }

    /// The system refuses a certificate nobody vouches for: the delegate then asks whether the user trusts the site.
    func testASelfSignedCertificateIsRefused() async throws {
        let refused = await SystemTrust.accepts(try trust())
        XCTAssertFalse(refused)
    }
}

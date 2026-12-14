import CoreDomain
import XCTest
@testable import SharedKit

/// The app's search reaching the tickets' servers for what this Mac does not store.
final class SearchServerTicketsTests: XCTestCase {
    private func account(_ id: String) -> Account {
        Account(id: id, workspaceId: "w", providerType: .zentao, handle: "me", baseUrl: "https://zt", credentialsRef: "secret:\(id)")
    }

    private func bug(_ id: String, account: String = "zt1", title: String = "T") -> Ticket {
        makeTicket("\(account):bug:\(id)", account: account, project: "\(account):bug", provider: .zentao, key: id, title: title, type: "Bug")
    }

    /// Each account's server, scripted: what it finds, or that it cannot be reached.
    private final class Servers: AccountSyncService, @unchecked Sendable {
        private let lock = NSLock()
        var finds: [String: Outcome<[Ticket]>] = [:]
        private(set) var asked: [String] = []
        func sync(accountId: String) async -> Outcome<Void> { .success(()) }
        func adapter(for account: Account) async -> ProviderAdapter? { nil }
        func searchServer(account: Account, query: String, kinds: [String], limit: Int) async -> Outcome<[Ticket]> {
            lock.withLock { asked.append("\(account.id)|\(query)|\(kinds.joined(separator: ","))|\(limit)") }
            return finds[account.id] ?? .success([])
        }
    }

    // MARK: SearchTicketsByKind

    func testATicketOnlyTheServerNamesIsListedAfterThoseWhoseTitleMatches() {
        let stored = [bug("1", title: "Wallet crash"), bug("2", title: "Receipt is blank"), bug("3", title: "Slow list"), bug("4", title: "Other")]
        let found = SearchTicketsByKind()(tickets: stored, query: "wallet", found: ["zt1:bug:3", "zt1:bug:2", "zt1:bug:1"])
        XCTAssertEqual(found.bugs.map(\.externalKey), ["1", "3", "2"], "the title match first, then the server's finds in its order")
        XCTAssertEqual(SearchTicketsByKind()(tickets: stored, query: "wallet").bugs.map(\.externalKey), ["1"])
    }

    // MARK: SearchServerTickets

    func testEveryAccountIsAskedAndTheirFindsComeInTheAccountsOrder() async {
        let servers = Servers()
        servers.finds = ["zt1": .success([bug("7")]), "zt2": .success([bug("9", account: "zt2")])]
        let found = await SearchServerTickets(servers)(accounts: [account("zt1"), account("zt2")], query: "wallet", kinds: ["bug"], limit: 30)
        XCTAssertEqual(found.value?.map(\.id), ["zt1:bug:7", "zt2:bug:9"])
        XCTAssertEqual(servers.asked.sorted(), ["zt1|wallet|bug|30", "zt2|wallet|bug|30"])
    }

    func testOneServerOutOfReachDoesNotHideWhatAnotherFound() async {
        let servers = Servers()
        servers.finds = ["zt1": .failure(.network("offline")), "zt2": .success([bug("9", account: "zt2")])]
        let some = await SearchServerTickets(servers)(accounts: [account("zt1"), account("zt2")], query: "wallet")
        XCTAssertEqual(some.value?.map(\.id), ["zt2:bug:9"])
        servers.finds["zt2"] = .failure(.auth("signed out"))
        let none = await SearchServerTickets(servers)(accounts: [account("zt1"), account("zt2")], query: "wallet")
        XCTAssertEqual(none.failure, .network("offline"), "nobody answered")
    }

    func testOneLetterAsksNoServerButANumberDoes() async {
        let servers = Servers()
        _ = await SearchServerTickets(servers)(accounts: [account("zt1")], query: " w ")
        XCTAssertTrue(servers.asked.isEmpty)
        _ = await SearchServerTickets(servers)(accounts: [account("zt1")], query: "7")
        _ = await SearchServerTickets(servers)(accounts: [], query: "wallet")
        XCTAssertEqual(servers.asked, ["zt1|7||10"])
    }

    // MARK: ServerTicketFinds

    @MainActor
    func testTheSameSearchIsNotAskedTwiceWhileItsAnswerStands() async {
        let servers = Servers()
        servers.finds = ["zt1": .success([bug("7")])]
        var now = Date(timeIntervalSince1970: 1_000)
        let finds = ServerTicketFinds(SearchServerTickets(servers), now: { now })
        let first = await finds.reach(accounts: [account("zt1")], query: "Wallet", kinds: [], limit: 10)
        XCTAssertEqual(first, .found)
        XCTAssertEqual(finds.found(" wallet ").map(\.id), ["zt1:bug:7"], "whatever the case typed")
        let again = await finds.reach(accounts: [account("zt1")], query: "wallet", kinds: [], limit: 10)
        XCTAssertEqual(again, .nothing)
        XCTAssertEqual(servers.asked.count, 1)
        // Another tab is another question; its finds are listed with the first's.
        servers.finds = ["zt1": .success([bug("7"), bug("8")])]
        _ = await finds.reach(accounts: [account("zt1")], query: "wallet", kinds: ["bug"], limit: 30)
        XCTAssertEqual(servers.asked.count, 2)
        XCTAssertEqual(Set(finds.found("wallet").map(\.id)), ["zt1:bug:7", "zt1:bug:8"])
        XCTAssertEqual(finds.found("walle"), [])
        now += 200
        XCTAssertEqual(finds.found("wallet"), [], "an old answer is not listed")
        _ = await finds.reach(accounts: [account("zt1")], query: "wallet", kinds: [], limit: 10)
        XCTAssertEqual(servers.asked.count, 3, "and is asked for again")
    }

    @MainActor
    func testAServerOutOfReachIsSaidAndAskedAgainNextTime() async {
        let servers = Servers()
        servers.finds = ["zt1": .failure(.network("offline"))]
        let finds = ServerTicketFinds(SearchServerTickets(servers))
        let failed = await finds.reach(accounts: [account("zt1")], query: "wallet", kinds: [], limit: 10)
        XCTAssertEqual(failed, .failed)
        servers.finds = ["zt1": .success([])]
        let nothing = await finds.reach(accounts: [account("zt1")], query: "wallet", kinds: [], limit: 10)
        XCTAssertEqual(nothing, .nothing)
        XCTAssertEqual(servers.asked.count, 2)
        let short = await finds.reach(accounts: [account("zt1")], query: "w", kinds: [], limit: 10)
        XCTAssertEqual(short, .nothing)
        XCTAssertEqual(servers.asked.count, 2)
    }

    // MARK: SyncCoordinator

    func testWhatAServerFindsIsStoredSoThatItCanBeOpened() async {
        let store = FakeStore(), adapter = FakeAdapter(), registry = FakeRegistry()
        registry.adapter = adapter
        let zt1 = account("zt1")
        store.accounts[zt1.id] = zt1
        store.secrets["secret:zt1"] = "pw"
        let coordinator = SyncCoordinator(tickets: store, workspaces: store, comments: store, activity: store, credentials: store, registry: registry,
                                          statusRepository: SyncTests.RecordingStatus(),
                                          attachmentCache: AttachmentFileCache(root: FileManager.default.temporaryDirectory.appendingPathComponent("wn-\(UUID())")))
        adapter.searched = [bug("7", title: "Wallet crash")]
        let found = await coordinator.searchServer(account: zt1, query: "wallet", kinds: ["bug"], limit: 10)
        XCTAssertEqual(found.value?.map(\.id), ["zt1:bug:7"])
        XCTAssertEqual(adapter.searches, ["wallet|bug|10"])
        XCTAssertEqual(store.tickets["zt1:bug:7"]?.title, "Wallet crash")
        // Found again and unchanged: nothing is written.
        let writes = store.ticketWrites
        _ = await coordinator.searchServer(account: zt1, query: "wallet", kinds: ["bug"], limit: 10)
        XCTAssertEqual(store.ticketWrites, writes)
        // No credentials: the account cannot be asked.
        store.secrets = [:]
        let signedOut = await coordinator.searchServer(account: zt1, query: "wallet", kinds: [], limit: 10)
        XCTAssertNil(signedOut.value)
    }
}

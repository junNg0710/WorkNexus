import AppKit
import CoreDomain
import CoreTools
import CoreUI
import SwiftUI
import XCTest
@testable import SharedKit

/// The app's search (⌘K) listing what a ticket's server finds, after what this Mac stores.
@MainActor
final class SpotlightServerSearchTests: XCTestCase {
    /// A server that knows a bug this Mac has never stored.
    private final class Server: AccountSyncService, TicketDetailService, @unchecked Sendable {
        var failure: Failure?
        var asked = 0
        func sync(accountId: String) async -> Outcome<Void> { .success(()) }
        func adapter(for account: Account) async -> ProviderAdapter? { nil }
        func refresh(ticket: Ticket) async -> Outcome<Void> { .success(()) }
        func postComment(ticket: Ticket, body: String) async -> Outcome<Void> { .success(()) }
        func searchServer(account: Account, query: String, kinds: [String], limit: Int) async -> Outcome<[Ticket]> {
            asked += 1
            if let failure { return .failure(failure) }
            guard account.providerType == .zentao else { return .success([]) }
            return .success([makeTicket("zt:bug:7962", account: "zt", project: "zt:bug", provider: .zentao, key: "7962", status: .inprogress,
                                        title: "Receive address is not refreshed", assignee: "Thanh", type: "Bug")])
        }
    }

    private func shell(_ server: Server, stored: [Ticket] = []) async -> ShellModel {
        let a = Workspace(id: "a", name: "Acme Corporation", shortCode: "AC", colorValue: 0xFF3B82F6)
        let live = LiveWorkspaces([a], [Account(id: "zt", workspaceId: "a", providerType: .zentao, handle: "thanh")])
        let fake = FakeStore()
        for t in stored { fake.tickets[t.id] = t }
        let services = AppServices(tickets: fake, workspaces: live, comments: fake, activity: fake, syncStatus: SyncTests.RecordingStatus(),
                                   settings: BoardControllerTests.FakeSettings(), credentials: fake, sync: server,
                                   ticketDetail: server, adapters: FakeRegistry())
        let m = ShellModel(services: services, registry: ToolRegistry())
        m.opensChatAtLaunch = false
        m.start()
        for _ in 0..<100 where !(m.loadedAccounts && m.loadedWorkspaces) { try? await Task.sleep(for: .milliseconds(10)) }
        return m
    }

    private func request(_ query: String, scope: String = WorkspaceSearch.all) -> PlaceSearchRequest {
        PlaceSearchRequest(query: query, all: false, scope: scope, options: [:])
    }

    func testABugThisMacNeverStoredIsListedOnceItsServerFoundIt() async {
        let server = Server()
        let search = WorkspaceSearch.make(model: await shell(server), chat: nil)
        let before = await search.search(request("wallet address"))
        XCTAssertEqual(before.map(\.id), [], "nothing stored says it")
        let reached = await search.reach?(request("wallet address"))
        XCTAssertEqual(reached, .found)
        let after = await search.search(request("wallet address"))
        XCTAssertEqual(after.map(\.id), ["ticket:zt:bug:7962"])
        XCTAssertEqual(after.first?.title, "Receive address is not refreshed")
        XCTAssertEqual(after.first?.subtitle, "#7962 · Thanh")
        // The tab of its kind lists it too; the tasks' does not.
        let bugs = await search.search(request("wallet address", scope: WorkspaceSearch.bugs))
        let tasks = await search.search(request("wallet address", scope: WorkspaceSearch.tasks))
        XCTAssertEqual(bugs.map(\.id), ["ticket:zt:bug:7962"]); XCTAssertEqual(tasks.map(\.id), [])
        // Asked once: the answer stands for the same words.
        let again = await search.reach?(request("wallet address"))
        XCTAssertEqual(again, .nothing)
        XCTAssertEqual(server.asked, 1)
    }

    func testAChatTabAndAServerOutOfReach() async {
        let server = Server()
        let search = WorkspaceSearch.make(model: await shell(server), chat: nil)
        let chatTab = await search.reach?(request("wallet", scope: "messages"))
        XCTAssertEqual(chatTab, .nothing, "a chat's tab has no ticket to look for")
        XCTAssertEqual(server.asked, 0)
        server.failure = .network("offline")
        let failed = await search.reach?(request("wallet"))
        XCTAssertEqual(failed, .failed)
    }

    /// The panel itself: the stored match at once, then the server's under it.
    func testThePanelListsTheServersFindUnderTheStoredOnes() async throws {
        let server = Server()
        let stored = makeTicket("zt:task:31", account: "zt", project: "zt:task", provider: .zentao, key: "31", title: "Receive screen polish", type: "Task")
        let m = await shell(server, stored: [stored])
        for _ in 0..<100 where m.detail.tickets.isEmpty { m.detail.start(); try? await Task.sleep(for: .milliseconds(10)) }
        m.spotlightQuery = "receive"
        let theme = AppTheme(settings: AppSettings())
        let host = NSHostingView(rootView: SpotlightSearch(model: m).environment(\.appTheme, theme).background(theme.colors.bg)
            .environment(\.colorScheme, theme.colorScheme))
        host.frame = NSRect(x: 0, y: 0, width: 900, height: 640)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host
        for _ in 0..<150 where server.asked == 0 { try? await Task.sleep(for: .milliseconds(10)) }
        try? await Task.sleep(for: .milliseconds(300))
        host.layoutSubtreeIfNeeded()
        XCTAssertEqual(server.asked, 1, "the panel asks the server once its own results are listed")
        let rep = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: rep)
        let out = URL(fileURLWithPath: "/tmp/wn-shared-render")
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        try rep.representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent("spotlight-server.png"))
    }
}

import CoreDomain
import XCTest
@testable import FeatureChat

@MainActor
final class ChatThreadSessionTests: XCTestCase {
    private func make(_ repo: ShellFakeRepository, chat: ChatConversation = ShellMake.chat("g", name: "Team"), active: Bool = true) -> ChatThreadSession {
        ChatThreadSession(accountId: "a", chat: chat, selfAccount: "me", repository: repo, period: { .all }, onFailure: { _ in }, isAppActive: { active })
    }

    func testOpeningRefreshesThenMarksReadAndCountsMembers() async {
        let repo = ShellFakeRepository()
        let session = make(repo)
        session.open()
        await ShellMake.expectEventually { repo.markReadCalls == ["g"] }
        XCTAssertEqual(repo.refreshCalls, ["g"])
        await ShellMake.expectEventually { session.memberCount == 7 }
    }

    /// Offline, opening a chat used to toast "Couldn't complete that: Chat is offline" each time; the offline strip says it.
    func testOpeningAChatOfflineShowsNoErrorButAnotherFailureDoes() async {
        var shown: [Failure] = []
        let repo = ShellFakeRepository(); repo.refreshResult = .failure(.network("Chat is offline"))
        let offline = ChatThreadSession(accountId: "a", chat: ShellMake.chat("g"), selfAccount: "me", repository: repo, period: { .all },
                                        onFailure: { shown.append($0) }, isAppActive: { true })
        offline.open()
        await ShellMake.expectEventually { repo.refreshCalls == ["g"] }
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertTrue(shown.isEmpty)

        let broken = ShellFakeRepository(); broken.refreshResult = .failure(.storage("disk"))
        let session = ChatThreadSession(accountId: "a", chat: ShellMake.chat("g"), selfAccount: "me", repository: broken, period: { .all },
                                        onFailure: { shown.append($0) }, isAppActive: { true })
        session.open()
        await ShellMake.expectEventually { shown == [.storage("disk")] }
    }

    func testOnlyNetworkAndCancelledBackgroundFailuresStayQuiet() {
        XCTAssertFalse(BackgroundChatFailure.shouldNotify(.network("Chat is offline")))
        XCTAssertFalse(BackgroundChatFailure.shouldNotify(.cancelled("chat switched")))
        XCTAssertTrue(BackgroundChatFailure.shouldNotify(.storage("disk")))
        XCTAssertTrue(BackgroundChatFailure.shouldNotify(.auth("expired")))
    }

    func testADirectChatHasNoMemberCount() async {
        let repo = ShellFakeRepository()
        let session = make(repo, chat: ShellMake.chat("d", type: .one2one, peer: 2))
        session.open()
        await ShellMake.expectEventually { !repo.refreshCalls.isEmpty }
        XCTAssertNil(session.memberCount)
    }

    func testNewUnreadMessagesAreMarkedReadOnlyWhileTheAppIsInFront() async {
        let repo = ShellFakeRepository()
        let front = make(repo, active: true)
        front.state.chat.unreadCount = 2
        front.unreadChanged(2)
        await ShellMake.expectEventually { repo.markReadCalls == ["g"] }
        front.unreadChanged(0)
        XCTAssertEqual(repo.markReadCalls.count, 1)

        let backRepo = ShellFakeRepository()
        let back = make(backRepo, active: false)
        back.unreadChanged(3)
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertTrue(backRepo.markReadCalls.isEmpty)
    }

    func testThePermissionsFollowTheChatAndSelf() {
        let repo = ShellFakeRepository()
        var chat = ShellMake.chat("g", name: "Team"); chat.committers = "$ADMINS"; chat.adminIds = [5]
        let session = make(repo, chat: chat)
        XCTAssertFalse(session.canSend)
        XCTAssertFalse(session.canPin)
        session.state.selfUserId = 5
        XCTAssertTrue(session.canSend)
        XCTAssertTrue(session.canPin)
    }

    /// ZenTao signs "junng" in as "JunNg": the group's owner must still be its owner (they had no Pin or Unpin).
    func testAnOwnerSignedInInAnotherCaseStillPins() {
        var chat = ShellMake.chat("g", name: "Team"); chat.ownerAccount = "JunNg"; chat.committers = "$ADMINS"
        let session = make(ShellFakeRepository(), chat: chat)
        session.state.selfAccount = "junng"
        XCTAssertTrue(session.canPin)
        XCTAssertTrue(session.canSend)
        session.state.selfAccount = "someone"
        XCTAssertFalse(session.canPin)
        chat.ownerAccount = ""
        session.state.chat = chat
        session.state.selfAccount = ""
        XCTAssertFalse(session.canPin, "no owner is not an owner without a name")
    }

    func testTheSearchBarMirrorsQueryAndJumpsIntoTheSharedState() async {
        let repo = ShellFakeRepository(); repo.searchResults = [Make.message("m", serverId: 42)]
        let session = make(repo)
        session.toggleSearch()
        XCTAssertTrue(session.search.isOpen)
        session.search.setQuery("find")
        XCTAssertEqual(session.state.searchQuery, "find")
        await ShellMake.expectEventually { session.search.matches.count == 1 }
        await session.search.step(1)
        XCTAssertEqual(session.state.jump?.serverId, 42)
        session.toggleSearch()
        XCTAssertFalse(session.search.isOpen)
        XCTAssertEqual(session.state.searchQuery, "")
    }

    func testPanelRules() {
        let state = ChatThreadState(accountId: "a", chat: ShellMake.chat("g"))
        XCTAssertNil(state.effectivePanel(infoRoom: false))
        XCTAssertEqual(state.effectivePanel(infoRoom: true), .info, "with room the info panel is always there")
        state.togglePanel(.pinned, infoRoom: true)
        XCTAssertEqual(state.effectivePanel(infoRoom: true), .pinned)
        state.togglePanel(.pinned, infoRoom: true)
        XCTAssertEqual(state.effectivePanel(infoRoom: true), .info, "closing returns to the info")
        state.togglePanel(.files, infoRoom: false)
        XCTAssertEqual(state.sidePanel, .files)
        state.backToInfo(infoRoom: false)
        XCTAssertEqual(state.sidePanel, .info)
        state.togglePanel(.info, infoRoom: false)
        XCTAssertNil(state.sidePanel)
        state.sidePanel = .thread(rootServerId: 3)
        XCTAssertEqual(state.effectivePanel(infoRoom: true), .thread(rootServerId: 3))
        state.sidePanel = .search
        XCTAssertNil(state.effectivePanel(infoRoom: false), "search is a bar, not a panel")
    }

    func testLayoutFitsTheWidth() {
        XCTAssertEqual(ChatShellLayout.of(width: 1500), ChatShellLayout(infoRoom: true, compactList: false, infoFits: true))
        XCTAssertEqual(ChatShellLayout.of(width: 1000), ChatShellLayout(infoRoom: false, compactList: false))
        XCTAssertEqual(ChatShellLayout.of(width: 800), ChatShellLayout(infoRoom: false, compactList: true))
        XCTAssertTrue(ChatShellLayout.of(width: 900, withList: false).infoRoom, "without a list the whole width is the thread")
        XCTAssertFalse(ChatShellLayout.of(width: 899, withList: false).infoRoom)
        // Collapsed by the user: the room is still there (the header toggle can bring the panel back), but it isn't used.
        let hidden = ChatShellLayout.of(width: 1500, infoHidden: true)
        XCTAssertFalse(hidden.infoRoom)
        XCTAssertTrue(hidden.infoFits)
    }
}

@MainActor
final class ChatHistoryDownloadModelTests: XCTestCase {
    func testNothingStartsWithoutASearchOrWhenTheHistoryIsComplete() async {
        let repo = ShellFakeRepository()
        let model = ChatHistoryDownloadModel(accountId: "a", chatGid: "g", repository: repo, period: { .all })
        await model.ensure(searching: false)
        XCTAssertEqual(model.phase, .idle)
        await model.ensure(searching: true)   // the fake's extent reaches the start
        XCTAssertEqual(model.phase, .idle)
    }

    func testItStartsWhenTheStoredHistoryFallsShortAndCanBeStopped() async {
        let repo = ShellFakeRepository()
        repo.extent = .success(ChatTimelineExtent(count: 3, oldestServerId: 50, oldestSentAt: Date(), reachesStart: false))
        let model = ChatHistoryDownloadModel(accountId: "a", chatGid: "g", repository: repo, period: { .all })
        await model.ensure(searching: true)
        if case .running = model.phase {} else { XCTFail("expected running, got \(model.phase)") }
        model.cancel()
        XCTAssertEqual(model.phase, .cancelled)
        model.reset()
        XCTAssertEqual(model.phase, .idle)
    }

    /// Closing the search bar during a download used to leave it "running": the next search took it as under way and never
    /// downloaded the older messages it needed.
    func testClosingTheSearchMidDownloadLetsTheNextSearchStartItAgain() async {
        let repo = ShellFakeRepository()
        repo.extent = .success(ChatTimelineExtent(count: 3, oldestServerId: 50, oldestSentAt: Date(), reachesStart: false))
        let model = ChatHistoryDownloadModel(accountId: "a", chatGid: "g", repository: repo, period: { .all })
        await model.ensure(searching: true)
        if case .running = model.phase {} else { return XCTFail("expected running, got \(model.phase)") }
        model.teardown()
        XCTAssertEqual(model.phase, .idle)
        await model.ensure(searching: true)
        if case .running = model.phase {} else { XCTFail("the next search starts the download again, got \(model.phase)") }
        model.teardown()
    }
}

@MainActor
final class ChatComposerDraftTests: XCTestCase {
    /// The chat pane is rebuilt for every chat: what was typed (mentions, caret) and staged comes back with the chat, and
    /// sending forgets it.
    func testADraftComesBackWithItsChatAndSendingForgetsIt() {
        let state = ChatThreadState(accountId: "a", chat: ShellMake.chat("g"))
        let first = ChatComposerController(state: state)
        first.model.insertMention(start: 0, end: 0, id: 7, name: "An")
        first.model.insertText("hello")
        state.stagedFiles = [StagedFile(name: "a.png", data: Data([1]), mimeType: "image/png")]
        first.keepDraft()

        let other = ChatComposerController(state: ChatThreadState(accountId: "a", chat: ShellMake.chat("h")))
        XCTAssertEqual(other.model.text, "", "another chat starts empty")
        let thread = ChatComposerController(state: ChatThreadState(accountId: "a", chat: ShellMake.chat("g")), threadRootId: 9)
        XCTAssertEqual(thread.model.text, "", "a reply thread has its own draft")

        let backState = ChatThreadState(accountId: "a", chat: ShellMake.chat("g"))
        let back = ChatComposerController(state: backState)
        XCTAssertEqual(back.model.text, "@An hello")
        XCTAssertEqual(back.model.messageText, "[@An](@#7) hello")
        XCTAssertEqual(backState.stagedFiles.map(\.name), ["a.png"])

        back.model.clear(); backState.stagedFiles = []; back.keepDraft()
        XCTAssertNil(ChatComposerDrafts.shared.draft(ChatComposerDrafts.key(accountId: "a", chatGid: "g", threadRootId: nil)))
    }

    /// A chat left with something typed says so in the chat list, from the moment it is left and until it is sent.
    func testAChatLeftWithADraftShowsItInTheList() {
        let drafts = ChatComposerDrafts.shared
        let state = ChatThreadState(accountId: "a", chat: ShellMake.chat("listed"))
        let composer = ChatComposerController(state: state)
        composer.model.insertText("see  you\nat 5")
        composer.keepDraft()
        XCTAssertNil(drafts.listLine(accountId: "a", chatGid: "listed"), "typing does not touch the list")

        composer.left()
        XCTAssertEqual(drafts.listLine(accountId: "a", chatGid: "listed"), "see you at 5", "on one line")
        XCTAssertNil(drafts.listLine(accountId: "b", chatGid: "listed"), "another account's chat is another chat")

        let back = ChatComposerController(state: ChatThreadState(accountId: "a", chat: ShellMake.chat("listed")))
        back.model.clear(); back.keepDraft()
        XCTAssertNil(drafts.listLine(accountId: "a", chatGid: "listed"), "sent or erased: the row goes back to the last message")
    }

    func testOnlyAChatsOwnComposerIsListedAndBlanksAreNotADraft() {
        let drafts = ChatComposerDrafts.shared
        let thread = ChatComposerController(state: ChatThreadState(accountId: "a", chat: ShellMake.chat("threaded")), threadRootId: 4)
        thread.model.insertText("a reply")
        thread.left()
        XCTAssertNil(drafts.listLine(accountId: "a", chatGid: "threaded"), "a reply thread has no row in the list")
        thread.model.clear(); thread.keepDraft()

        let blank = ChatComposerController(state: ChatThreadState(accountId: "a", chat: ShellMake.chat("blank")))
        blank.model.insertText("  \n ")
        blank.left()
        XCTAssertNil(drafts.listLine(accountId: "a", chatGid: "blank"))
        blank.model.clear(); blank.keepDraft()

        let filesState = ChatThreadState(accountId: "a", chat: ShellMake.chat("files"))
        let files = ChatComposerController(state: filesState)
        filesState.stagedFiles = [StagedFile(name: "a.png", data: Data([1])), StagedFile(name: "b.pdf", data: Data([2]))]
        files.left()
        XCTAssertEqual(drafts.listLine(accountId: "a", chatGid: "files"), "a.png, b.pdf", "files waiting to be sent are a draft too")
        filesState.stagedFiles = []; files.keepDraft()
        XCTAssertNil(drafts.listLine(accountId: "a", chatGid: "files"))
    }
}

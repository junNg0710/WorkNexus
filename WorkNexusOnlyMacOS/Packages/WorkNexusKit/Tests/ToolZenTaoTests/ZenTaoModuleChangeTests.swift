import CoreDomain
import XCTest
@testable import ToolZenTao

/// Deleting and moving a board's module: where a drag lands, what goes to ZenTao, and the tree afterwards.
final class ZenTaoModuleChangeTests: XCTestCase {
    // MARK: Where a drag lands

    private let paths: [(id: String, path: String)] = [
        ("1", "Chat"), ("2", "Chat/Share"), ("3", "Chat/Voice"), ("4", "Wallet"), ("5", "Wallet/Pay"),
    ]

    func testADropAboveOrBelowAModuleOrdersItAmongThatModulesSiblings() {
        let plan = PlanZenTaoModuleMove()
        XCTAssertEqual(plan("3", onto: "2", .before, paths: paths), ZenTaoModuleMove(moduleId: "3", parentId: "1", order: ["3", "2"]))
        XCTAssertEqual(plan("5", onto: "2", .after, paths: paths), ZenTaoModuleMove(moduleId: "5", parentId: "1", order: ["2", "5", "3"]))
        XCTAssertEqual(plan("4", onto: "1", .before, paths: paths), ZenTaoModuleMove(moduleId: "4", parentId: nil, order: ["4", "1"]))
    }

    func testADropOnAModulePutsItInsideAtTheEnd() {
        let plan = PlanZenTaoModuleMove()
        XCTAssertEqual(plan("2", onto: "4", .inside, paths: paths), ZenTaoModuleMove(moduleId: "2", parentId: "4", order: ["5", "2"]))
        XCTAssertEqual(plan("5", onto: nil, .inside, paths: paths), ZenTaoModuleMove(moduleId: "5", parentId: nil, order: ["1", "4", "5"]),
                       "on All modules: to the top of the tree")
    }

    func testADropThatChangesNothingOrCannotBeIsNone() {
        let plan = PlanZenTaoModuleMove()
        XCTAssertNil(plan("2", onto: "2", .inside, paths: paths), "onto itself")
        XCTAssertNil(plan("1", onto: "2", .inside, paths: paths), "into a module inside it")
        XCTAssertNil(plan("1", onto: "3", .after, paths: paths), "beside a module inside it")
        XCTAssertNil(plan("2", onto: "3", .before, paths: paths), "already right there")
        XCTAssertEqual(plan("2", onto: "1", .inside, paths: paths), ZenTaoModuleMove(moduleId: "2", parentId: "1", order: ["3", "2"]),
                       "on its own parent: to the end there")
    }

    // MARK: What goes to ZenTao

    /// A stub ZenTao of `version` whose bug form lists `modules`, changed by what is posted to the module pages.
    private func forms(version: String = "21.6.beta", modules initial: [String: String],
                       roots: [String: String] = [:]) -> (ZenTaoTicketForms, StubServer) {
        let lock = NSLock()
        nonisolated(unsafe) var modules = initial
        let server = StubServer { req in
            if req.path.hasSuffix("/tokens") { return .json(["token": "t"]) }
            if req.path.hasSuffix("/index.php"), req.query("mode") == "getconfig" { return .json(["version": version]) }
            if req.path.contains("tree-delete") {
                let id = req.path.split(separator: "-").dropLast().last.map(String.init) ?? ""
                lock.withLock { modules = modules.filter { $0.key != id && !$0.value.hasPrefix((modules[id] ?? "?") + "/") } }
                return .json(["result": "success"])
            }
            if req.path.contains("tree-edit"), req.method == "GET" {
                let id = req.path.split(separator: "-")[2]
                return .json(["module": ["id": String(id), "root": roots[String(id)] ?? "5", "parent": "0", "name": "n", "short": "s",
                                         "owner": "thanh", "branch": "0"],
                              "users": ["": "", "thanh": "Thanh", "lan": "Lan"], "optionMenu": ["0": "/", "3": "/Chat"]])
            }
            if req.path.contains("tree-edit") || req.path.contains("tree-updateOrder") { return .json(["result": "success"]) }
            return .json(["modulePairs": lock.withLock { modules }, "moduleOptionMenu": lock.withLock { modules }])
        }
        return (ZenTaoTicketForms(client: makeClient(server, base: "https://z.example.com/zentao")), server)
    }

    func testDeletingTakesTheWayOfTheSitesVersion() async throws {
        XCTAssertEqual(ZenTaoTicketForms.deletesByModuleAlone("21.6.beta"), true)
        XCTAssertEqual(ZenTaoTicketForms.deletesByModuleAlone("20.0"), true)
        XCTAssertEqual(ZenTaoTicketForms.deletesByModuleAlone("18.10"), false)
        XCTAssertNil(ZenTaoTicketForms.deletesByModuleAlone("biz8.5"), "paid editions number their versions otherwise")

        let (modern, server) = forms(modules: ["3": "/Chat", "7": "/Chat/Share", "4": "/Wallet"])
        let after = try await modern.deleteModule(rootId: "5", bugs: true, moduleId: "3")
        XCTAssertEqual(after.map(\.label), ["/Wallet"])
        let post = try XCTUnwrap(server.requests.last { $0.method == "POST" })
        XCTAssertTrue(post.path.hasSuffix("/tree-delete-3-yes.json"))

        let (legacy, old) = forms(version: "18.10", modules: ["3": "/Chat", "4": "/Wallet"])
        _ = try? await legacy.deleteModule(rootId: "5", bugs: true, moduleId: "3")
        XCTAssertTrue(old.requests.contains { $0.method == "POST" && $0.path.hasSuffix("/tree-delete-5-3-yes.json") })
    }

    func testNothingIsDeletedWhereTheVersionIsNotKnown() async {
        let (f, server) = forms(version: "", modules: ["3": "/Chat"])
        do {
            _ = try await f.deleteModule(rootId: "5", bugs: true, moduleId: "3")
            XCTFail("expected a failure")
        } catch {
            guard case .validation = error as? Failure else { return XCTFail("expected a validation failure") }
        }
        XCTAssertFalse(server.requests.contains { $0.path.contains("tree-delete") })
    }

    func testAMoveSendsTheModuleBackUnderItsNewParentThenTheOrder() async throws {
        let (f, server) = forms(modules: ["3": "/Chat", "4": "/Wallet", "7": "/Wallet/Share"])
        // The stub does not move it, so the list read back says it did not go.
        do {
            _ = try await f.moveModule(rootId: "5", bugs: true, move: ZenTaoModuleMove(moduleId: "7", parentId: "3", order: ["7"]))
        } catch {
            XCTAssertTrue((error as? Failure)?.message.contains("did not move") == true)
        }
        let edit = try XCTUnwrap(server.requests.first { $0.method == "POST" && $0.path.contains("tree-edit") })
        XCTAssertTrue(edit.path.hasSuffix("/tree-edit-7-bug.json"))
        XCTAssertEqual(edit.field("parent"), "3")
        XCTAssertEqual(edit.field("name"), "n")
        XCTAssertEqual(edit.field("owner"), "thanh", "what is not changed goes back as it was")
        XCTAssertNil(edit.field("uid"), "ZenTao writes every posted field into the module")
        let order = try XCTUnwrap(server.requests.first { $0.path.contains("tree-updateOrder") })
        XCTAssertTrue(order.path.hasSuffix("/tree-updateOrder-5-bug-7.json"))
        XCTAssertEqual(order.field("orders[7]"), "10")
    }

    func testAModuleNeverMovesUnderAnotherProductsOrExecutionsModule() async {
        let (f, server) = forms(modules: ["3": "/Chat", "7": "/Share"], roots: ["3": "9"])
        do {
            _ = try await f.moveModule(rootId: "5", bugs: false, move: ZenTaoModuleMove(moduleId: "7", parentId: "3", order: ["7"]))
            XCTFail("expected a failure")
        } catch {}
        XCTAssertFalse(server.requests.contains { $0.method == "POST" && $0.path.contains("tree-") }, "nothing was changed")
    }

    func testTheEditFormIsWhatZenTaosEditPageHas() async throws {
        let (f, _) = forms(modules: ["3": "/Chat", "7": "/Share"])
        let form = try await f.moduleForm(bugs: true, moduleId: "7")
        XCTAssertEqual(form.name, "n"); XCTAssertEqual(form.short, "s"); XCTAssertEqual(form.owner, "thanh")
        XCTAssertNil(form.parentId, "0 is the top")
        XCTAssertTrue(form.hasOwner)
        XCTAssertEqual(Set(form.owners.map(\.value)), ["lan", "thanh"], "nobody is not a person")
        XCTAssertEqual(form.parents.map(\.value), ["3"], "the top is not a module")
    }

    func testSavingSendsEveryFieldOfTheEditPageAndChecksZenTaoTookThem() async throws {
        let (f, server) = forms(modules: ["3": "/Chat", "7": "/Share"])
        do {
            _ = try await f.saveModule(rootId: "5", bugs: true, moduleId: "7",
                                       changes: ZenTaoModuleChanges(name: " Sharing ", short: "sh", owner: "lan", parentId: "3"))
            XCTFail("the stub keeps the old name")
        } catch {
            XCTAssertTrue((error as? Failure)?.message.contains("did not save") == true)
        }
        let edit = try XCTUnwrap(server.requests.first { $0.method == "POST" && $0.path.contains("tree-edit") })
        XCTAssertTrue(edit.path.hasSuffix("/tree-edit-7-bug.json"))
        XCTAssertEqual(edit.field("name"), "Sharing")
        XCTAssertEqual(edit.field("short"), "sh")
        XCTAssertEqual(edit.field("owner"), "lan")
        XCTAssertEqual(edit.field("parent"), "3")
        XCTAssertEqual(edit.field("root"), "5")
        XCTAssertNil(edit.field("uid"))
    }

    func testAModuleIsUnderItsParentByThePaths() {
        let list = [FormOption(value: "3", label: "/Chat"), FormOption(value: "7", label: "/Chat/Share")]
        XCTAssertTrue(ZenTaoTicketForms.isUnder("7", parent: "3", in: list))
        XCTAssertFalse(ZenTaoTicketForms.isUnder("7", parent: nil, in: list))
        XCTAssertTrue(ZenTaoTicketForms.isUnder("3", parent: nil, in: list))
    }
}

private final class ChangingModuleEditor: ZenTaoModuleEditor, @unchecked Sendable {
    var result: [FormOption] = []
    var moves: [ZenTaoModuleMove] = []
    var saves: [(String, ZenTaoModuleChanges)] = []
    func addModule(accountId: String, rootId: String, bugs: Bool, name: String, parentId: String?) async -> Outcome<[FormOption]> { .success(result) }
    func deleteModule(accountId: String, rootId: String, bugs: Bool, moduleId: String) async -> Outcome<[FormOption]> { .success(result) }
    func moveModule(accountId: String, rootId: String, bugs: Bool, move: ZenTaoModuleMove) async -> Outcome<[FormOption]> {
        moves.append(move)
        return .success(result)
    }
    func saveModule(accountId: String, rootId: String, bugs: Bool, moduleId: String, changes: ZenTaoModuleChanges) async -> Outcome<[FormOption]> {
        saves.append((moduleId, changes))
        return .success(result)
    }
}

@MainActor
final class ZenTaoModuleTreeChangeTests: XCTestCase {
    private func env(_ editor: ChangingModuleEditor) -> BoardsEnv {
        let env = BoardsEnv(section: ZentaoSection.tasks, moduleEditor: editor)
        env.state.openExecution(env.execution("e1"))
        env.state.moduleNames["t:zt1:e1"] = .loaded([ZentaoModulePath(id: "3", path: "Chat"), ZentaoModulePath(id: "4", path: "Wallet"),
                                                     ZentaoModulePath(id: "7", path: "Wallet/Share")])
        return env
    }

    func testDeletingThePickedModuleShowsAllModules() async {
        let editor = ChangingModuleEditor()
        editor.result = [FormOption(value: "3", label: "/Chat")]
        let env = env(editor)
        env.state.taskBoard.selectModule("7")
        let failure = await env.state.deleteModule("4", bugs: false)
        XCTAssertNil(failure)
        XCTAssertEqual(env.state.boardModuleNames(bugs: false).value, [ZentaoModulePath(id: "3", path: "Chat")])
        XCTAssertTrue(env.state.taskBoard.filter.modules.isEmpty, "the module picked went with the one deleted")
    }

    func testADropIntoAFoldedModuleOpensIt() async {
        let editor = ChangingModuleEditor()
        editor.result = [FormOption(value: "4", label: "/Wallet"), FormOption(value: "7", label: "/Wallet/Share"),
                         FormOption(value: "3", label: "/Wallet/Chat")]
        let env = env(editor)
        env.state.collapsedModules = ["4"]
        XCTAssertFalse(env.state.canDropModule("4", onto: "7", .inside, bugs: false), "not into a module inside it")
        XCTAssertTrue(env.state.canDropModule("3", onto: "4", .inside, bugs: false))
        let failure = await env.state.moveModule("3", onto: "4", .inside, bugs: false)
        XCTAssertNil(failure)
        XCTAssertEqual(editor.moves, [ZenTaoModuleMove(moduleId: "3", parentId: "4", order: ["7", "3"])])
        XCTAssertFalse(env.state.collapsedModules.contains("4"))
    }

    func testUpAndDownMoveAModuleAPlaceAmongTheModulesBesideIt() async {
        let editor = ChangingModuleEditor()
        let env = env(editor)
        XCTAssertFalse(env.state.canMoveModuleStep("3", up: true, bugs: false), "already first")
        XCTAssertTrue(env.state.canMoveModuleStep("3", up: false, bugs: false))
        XCTAssertFalse(env.state.canMoveModuleStep("7", up: true, bugs: false), "alone inside Wallet")
        XCTAssertEqual(env.state.moduleParentId("7", bugs: false), "4")
        XCTAssertNil(env.state.moduleParentId("4", bugs: false))
        let failure = await env.state.moveModuleStep("4", up: true, bugs: false)
        XCTAssertNil(failure)
        XCTAssertEqual(editor.moves, [ZenTaoModuleMove(moduleId: "4", parentId: nil, order: ["4", "3"])])
    }

    func testFoldAllFoldsTheModulesThatHaveModulesInside() {
        let env = env(ChangingModuleEditor())
        XCTAssertEqual(env.state.modulesWithChildren(bugs: false), ["4"])
    }

    func testAnEditKeepsItsOwnNameButNotAnotherModulesBesideIt() async {
        let editor = ChangingModuleEditor()
        editor.result = [FormOption(value: "3", label: "/Chat"), FormOption(value: "4", label: "/Wallet")]
        let env = env(editor)
        XCTAssertNil(env.state.moduleRenameProblem("3", name: "Chat", parentId: nil, bugs: false))
        XCTAssertEqual(env.state.moduleRenameProblem("3", name: "wallet", parentId: nil, bugs: false), .exists)
        let refused = await env.state.saveModule("3", changes: ZenTaoModuleChanges(name: "Wallet"), bugs: false)
        XCTAssertNotNil(refused)
        XCTAssertTrue(editor.saves.isEmpty, "nothing sent")
        let failure = await env.state.saveModule("3", changes: ZenTaoModuleChanges(name: "Chats", parentId: "4"), bugs: false)
        XCTAssertNil(failure)
        XCTAssertEqual(editor.saves.first?.1, ZenTaoModuleChanges(name: "Chats", parentId: "4"))
    }
}

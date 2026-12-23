/// Not in the Flutter app.
import CoreDomain
import Foundation

/// Deleting and moving a board's module the way ZenTao's own module page does (`tree-delete`, `tree-edit`,
/// `tree-updateOrder`). Each change is told done by the module list read back afterwards, as adding one is.
extension ZenTaoTicketForms {
    /// Deletes module `moduleId` of product (`bugs`) or execution `rootId`, and the modules inside it. ZenTao moves their
    /// tickets to the module's parent.
    func deleteModule(rootId: String, bugs: Bool, moduleId: String) async throws -> [FormOption] {
        let before = try await boardModules(rootId: rootId, bugs: bugs)
        guard before.contains(where: { $0.value == moduleId }) else { throw Failure.notFound("The module is no longer there") }
        let reply = try await client.classicPost(try await deletePath(rootId: rootId, moduleId: moduleId), .form(ZenTaoForm()))
        if let refused = Self.refusal(reply.data) { throw Failure.validation(refused) }
        let after = try await boardModules(rootId: rootId, bugs: bugs)
        guard !after.contains(where: { $0.value == moduleId }) else {
            throw Failure.validation("ZenTao did not delete the module. Your account may not be allowed to manage modules.")
        }
        return after
    }

    /// Where a module is deleted. ZenTao 20+ names it alone (`tree-delete-{module}-yes`); 18.x put its root first
    /// (`tree-delete-{root}-{module}-yes`). Sent the other way, either deletes another module - so the way is taken from
    /// the version the site gives, and nothing is deleted where it is not known.
    func deletePath(rootId: String, moduleId: String) async throws -> String {
        guard let version = await client.serverVersion(), let modern = Self.deletesByModuleAlone(version) else {
            throw Failure.validation("This ZenTao's version is not known here: delete the module on ZenTao's site")
        }
        return modern ? "tree-delete-\(moduleId)-yes" : "tree-delete-\(rootId)-\(moduleId)-yes"
    }

    /// Whether ZenTao `version` ("21.6.beta", "18.10") deletes a module by its id alone; nil for versions not known
    /// here (the paid editions number theirs otherwise).
    static func deletesByModuleAlone(_ version: String) -> Bool? {
        let major = version.trimmingCharacters(in: .whitespaces).prefix { $0.isNumber }
        guard let n = Int(major) else { return nil }
        return n >= 20
    }

    /// Puts module `move.moduleId` under `move.parentId` (nil: the top) and orders the modules there as `move.order`.
    /// Only among one product's or execution's modules: ZenTao would take a parent from another and break its tree.
    func moveModule(rootId: String, bugs: Bool, move: ZenTaoModuleMove) async throws -> [FormOption] {
        let type = bugs ? "bug" : "task"
        let before = try await boardModules(rootId: rootId, bugs: bugs)
        guard before.contains(where: { $0.value == move.moduleId }) else { throw Failure.notFound("The module is no longer there") }
        let module = try await editedModule(move.moduleId, type: type)
        if (str(module["parent"]) ?? "0") != (move.parentId ?? "0") {
            try await post(module, id: move.moduleId, type: type,
                           changes: ZenTaoModuleChanges(name: str(module["name"]) ?? "", short: str(module["short"]) ?? "",
                                                        owner: str(module["owner"]) ?? "", parentId: move.parentId))
        }
        var orders = ZenTaoForm()
        for (i, id) in move.order.enumerated() { orders.put("orders[\(id)]", "\((i + 1) * 10)") }
        let reply = try await client.classicPost("tree-updateOrder-\(rootId)-\(type)-\(move.moduleId)", .form(orders))
        if let refused = Self.refusal(reply.data) { throw Failure.validation(refused) }
        let after = try await boardModules(rootId: rootId, bugs: bugs)
        guard Self.isUnder(move.moduleId, parent: move.parentId, in: after) else {
            throw Failure.validation("ZenTao did not move the module. Your account may not be allowed to manage modules.")
        }
        return after
    }

    /// Module `moduleId` as its edit page has it, with the people and parents that page offers.
    func moduleForm(bugs: Bool, moduleId: String) async throws -> ZenTaoModuleForm {
        let p = try await page("tree-edit-\(moduleId)-\(bugs ? "bug" : "task")")
        guard let module = asMap(p["module"]) else { throw Failure.notFound("ZenTao did not return the module") }
        let parent = str(module["parent"]) ?? "0"
        return ZenTaoModuleForm(id: moduleId, name: zentaoText(module["name"]), short: zentaoText(module["short"]),
                                owner: str(module["owner"]) ?? "", parentId: parent == "0" ? nil : parent, hasOwner: bugs,
                                owners: zentaoOptions(p["users"]), parents: zentaoOptions(p["optionMenu"]))
    }

    /// Saves `changes` to module `moduleId` through its edit page, and reads the list back to see they were taken.
    func saveModule(rootId: String, bugs: Bool, moduleId: String, changes: ZenTaoModuleChanges) async throws -> [FormOption] {
        let type = bugs ? "bug" : "task"
        let module = try await editedModule(moduleId, type: type)
        try await post(module, id: moduleId, type: type, changes: changes)
        let after = try await boardModules(rootId: rootId, bugs: bugs)
        let name = after.first { $0.value == moduleId }.map { Self.lastPart($0.label) }
        guard name == changes.name.trimmingCharacters(in: .whitespaces).lowercased(),
              Self.isUnder(moduleId, parent: changes.parentId, in: after) else {
            throw Failure.validation("ZenTao did not save the module. Your account may not be allowed to manage modules.")
        }
        return after
    }

    /// Posts module `id`'s edit page with `changes`. A new parent must be of the module's own product or execution:
    /// ZenTao would take one from another and break its tree.
    private func post(_ module: JSON, id: String, type: String, changes: ZenTaoModuleChanges) async throws {
        if let parentId = changes.parentId, parentId != (str(module["parent"]) ?? "0") {
            let target = try await editedModule(parentId, type: type)
            guard str(target["root"]) == str(module["root"]) else {
                throw Failure.validation("A module can only move among the modules of its own product or execution")
            }
        }
        // The page posts every field of the module: the ones not changed go back as they are. Nothing else goes (not
        // even the form `uid` other writes carry): ZenTao writes every posted field into the module's row.
        var form = ZenTaoForm()
        form.put("root", str(module["root"]) ?? "")
        form.put("branch", str(module["branch"]) ?? "0")
        form.put("name", changes.name.trimmingCharacters(in: .whitespaces))
        form.put("short", changes.short.trimmingCharacters(in: .whitespaces))
        form.put("owner", changes.owner)
        form.put("parent", changes.parentId ?? "0")
        let reply = try await client.classicPost("tree-edit-\(id)-\(type)", .form(form))
        if let refused = Self.refusal(reply.data) { throw Failure.validation(refused) }
    }

    /// Module `id` as its edit page has it (root, parent, name, short name, owner, branch).
    private func editedModule(_ id: String, type: String) async throws -> JSON {
        guard let module = asMap(try await page("tree-edit-\(id)-\(type)")["module"]) else {
            throw Failure.notFound("ZenTao did not return the module")
        }
        return module
    }

    /// Whether module `id` sits right under `parent` (nil: at the top) in `list`, by their paths.
    static func isUnder(_ id: String, parent: String?, in list: [FormOption]) -> Bool {
        func parts(_ id: String) -> [String]? { list.first { $0.value == id }.map { PlanZenTaoModuleMove.parts($0.label) } }
        guard let moved = parts(id) else { return false }
        guard let parent else { return moved.count == 1 }
        return parts(parent).map { $0 == Array(moved.dropLast()) } ?? false
    }
}

extension ZenTaoClient {
    /// The ZenTao version the site gives anyone who asks (`index.php?mode=getconfig`), or nil when it gives none.
    func serverVersion() async -> String? {
        guard let address = try? url("\(baseUrl)/index.php", query: [("mode", "getconfig")]),
              let reply = try? await perform(ZenTaoRequest(url: address)) else { return nil }
        return classicPayload(reply.data).flatMap { str($0["version"]) }.flatMap { $0.isEmpty ? nil : $0 }
    }
}

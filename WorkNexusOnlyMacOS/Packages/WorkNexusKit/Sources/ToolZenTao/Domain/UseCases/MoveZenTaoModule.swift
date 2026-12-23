/// Not in the Flutter app.
import CoreDomain
import Foundation

/// Where a module dragged in the tree is let go, against the module under the pointer: above it, below it, or on it
/// (inside it).
public enum ZenTaoModuleDrop: Sendable, Equatable { case before, after, inside }

/// What moving a module asks of ZenTao: its new parent (nil: the top of the tree) and the order of the modules under
/// that parent afterwards, the moved one among them.
public struct ZenTaoModuleMove: Equatable, Sendable {
    public var moduleId: String
    public var parentId: String?
    public var order: [String]
    public init(moduleId: String, parentId: String?, order: [String]) {
        self.moduleId = moduleId; self.parentId = parentId; self.order = order
    }
}

/// Works out a drag in a board's module tree. `paths` are its modules (id and path, "Chat/Share") in ZenTao's order;
/// `targetId` nil is the tree's top ("All modules"). Nil when the drop changes nothing, or cannot be: onto the module
/// itself or one inside it.
public struct PlanZenTaoModuleMove: Sendable {
    public init() {}

    public func callAsFunction(_ moduleId: String, onto targetId: String?, _ drop: ZenTaoModuleDrop,
                               paths: [(id: String, path: String)]) -> ZenTaoModuleMove? {
        let parts = Dictionary(paths.map { ($0.id, Self.parts($0.path)) }, uniquingKeysWith: { first, _ in first })
        guard let moved = parts[moduleId], !moved.isEmpty else { return nil }
        let byPath = Dictionary(paths.map { (Self.parts($0.path), $0.id) }, uniquingKeysWith: { first, _ in first })
        func parent(_ p: [String]) -> String? { p.count > 1 ? byPath[Array(p.dropLast())] : nil }
        func children(of id: String?) -> [String] {
            paths.filter { parts[$0.id].map { !$0.isEmpty && parent($0) == id } ?? false }.map(\.id)
        }

        let newParent: String?
        if let targetId {
            guard targetId != moduleId, let t = parts[targetId] else { return nil }
            // Not into itself, nor into a module inside it.
            if t.count > moved.count, Array(t.prefix(moved.count)) == moved { return nil }
            newParent = drop == .inside ? targetId : parent(t)
        } else {
            newParent = nil
        }
        var order = children(of: newParent).filter { $0 != moduleId }
        switch (drop, targetId) {
        case (.before, let t?): order.insert(moduleId, at: order.firstIndex(of: t) ?? order.count)
        case (.after, let t?): order.insert(moduleId, at: (order.firstIndex(of: t).map { $0 + 1 }) ?? order.count)
        default: order.append(moduleId)
        }
        let oldParent = parent(moved)
        if oldParent == newParent, children(of: oldParent) == order { return nil }
        return ZenTaoModuleMove(moduleId: moduleId, parentId: newParent, order: order)
    }

    /// A path's parts as they are compared ("Chat / Share" and "chat/share" are one).
    static func parts(_ path: String) -> [String] {
        path.split(separator: "/").map { $0.trimmingCharacters(in: .whitespaces).lowercased() }.filter { !$0.isEmpty }
    }
}

/// Deletes a module of a board's tree (with the modules inside it).
public struct DeleteZenTaoModule: Sendable {
    let editor: ZenTaoModuleEditor
    public init(_ editor: ZenTaoModuleEditor) { self.editor = editor }
    public func callAsFunction(accountId: String, rootId: String, bugs: Bool, moduleId: String) async -> Outcome<[FormOption]> {
        await editor.deleteModule(accountId: accountId, rootId: rootId, bugs: bugs, moduleId: moduleId)
    }
}

/// Moves a module of a board's tree as `PlanZenTaoModuleMove` worked out.
public struct MoveZenTaoModule: Sendable {
    let editor: ZenTaoModuleEditor
    public init(_ editor: ZenTaoModuleEditor) { self.editor = editor }
    public func callAsFunction(accountId: String, rootId: String, bugs: Bool, move: ZenTaoModuleMove) async -> Outcome<[FormOption]> {
        await editor.moveModule(accountId: accountId, rootId: rootId, bugs: bugs, move: move)
    }
}

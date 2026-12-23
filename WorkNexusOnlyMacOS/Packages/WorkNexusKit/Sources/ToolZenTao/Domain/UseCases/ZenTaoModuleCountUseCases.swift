/// Not in the Flutter app: counting a board's tickets by module from what ZenTao says of each module.
import Foundation

/// A module and the module it is in (nil: at the top of the tree).
public struct ZenTaoModuleLink: Sendable, Equatable {
    public var id: String
    public var parent: String?
    public init(id: String, parent: String?) { self.id = id; self.parent = parent }
}

/// Which module each module is in, from the paths ZenTao lists them by ("Team/Long" is in "Team"), in ZenTao's order.
/// A module whose folder is not listed hangs from the nearest folder that is, or from the top.
public struct LinkZenTaoModules: Sendable {
    public init() {}
    public func callAsFunction(paths: [(id: String, path: String)]) -> [ZenTaoModuleLink] {
        let listed = paths.compactMap { e -> (id: String, parts: [String])? in
            let parts = BuildZenTaoModuleTree.parts(e.path)
            return e.id != "0" && !parts.isEmpty ? (e.id, parts) : nil
        }
        var byPath: [String: String] = [:]
        for m in listed { byPath[m.parts.joined(separator: "/")] = byPath[m.parts.joined(separator: "/")] ?? m.id }
        return listed.map { m in
            var parent: String?
            var n = m.parts.count - 1
            while n > 0, parent == nil {
                parent = byPath[m.parts.prefix(n).joined(separator: "/")]
                n -= 1
            }
            return ZenTaoModuleLink(id: m.id, parent: parent == m.id ? nil : parent)
        }
    }
}

/// Each module's own tickets, from what ZenTao counts for a module: its tickets with those of the modules inside it.
/// `whole` is the view's total, so what no module accounts for is the tickets in no module (`"0"`). Modules with no
/// ticket are left out; a module ZenTao was not asked about counts as none.
public struct OwnZenTaoModuleCounts: Sendable {
    public init() {}
    public func callAsFunction(totals: [String: Int], modules: [ZenTaoModuleLink], whole: Int) -> [String: Int] {
        var inside: [String: Int] = [:]
        var top = 0
        for m in modules {
            let n = totals[m.id] ?? 0
            if let parent = m.parent { inside[parent, default: 0] += n } else { top += n }
        }
        var out: [String: Int] = [:]
        for m in modules {
            let own = (totals[m.id] ?? 0) - (inside[m.id] ?? 0)
            if own > 0 { out[m.id] = own }
        }
        if whole > top { out["0"] = whole - top }
        return out
    }
}

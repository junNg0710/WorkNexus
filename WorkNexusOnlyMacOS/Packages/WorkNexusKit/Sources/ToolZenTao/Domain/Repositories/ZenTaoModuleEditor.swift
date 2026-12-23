/// Not in the Flutter app.
import CoreDomain
import Foundation

/// The modules of a ZenTao board - a product's (bugs) or an execution's (tasks) - and adding, deleting and moving one.
public protocol ZenTaoModuleEditor: Sendable {
    /// Adds module `name` to product `rootId`'s bug modules (`bugs`) or execution `rootId`'s task modules, under module
    /// `parentId` (nil: at the top). Returns the module list as ZenTao has it afterwards (id and path, in its order).
    func addModule(accountId: String, rootId: String, bugs: Bool, name: String, parentId: String?) async -> Outcome<[FormOption]>
    /// Deletes module `moduleId` of the board, with the modules inside it (ZenTao moves their tickets to its parent).
    /// Returns the module list afterwards.
    func deleteModule(accountId: String, rootId: String, bugs: Bool, moduleId: String) async -> Outcome<[FormOption]>
    /// Puts a module under another parent and in another place among the modules there (`PlanZenTaoModuleMove`).
    /// Returns the module list afterwards.
    func moveModule(accountId: String, rootId: String, bugs: Bool, move: ZenTaoModuleMove) async -> Outcome<[FormOption]>
    /// Module `moduleId` as its edit page has it, with the choices that page offers.
    func moduleForm(accountId: String, rootId: String, bugs: Bool, moduleId: String) async -> Outcome<ZenTaoModuleForm>
    /// Saves `changes` to module `moduleId`. Returns the module list afterwards.
    func saveModule(accountId: String, rootId: String, bugs: Bool, moduleId: String, changes: ZenTaoModuleChanges) async -> Outcome<[FormOption]>
}

public extension ZenTaoModuleEditor {
    func deleteModule(accountId: String, rootId: String, bugs: Bool, moduleId: String) async -> Outcome<[FormOption]> {
        .failure(.unexpected("Modules cannot be deleted here"))
    }
    func moveModule(accountId: String, rootId: String, bugs: Bool, move: ZenTaoModuleMove) async -> Outcome<[FormOption]> {
        .failure(.unexpected("Modules cannot be moved here"))
    }
    func moduleForm(accountId: String, rootId: String, bugs: Bool, moduleId: String) async -> Outcome<ZenTaoModuleForm> {
        .failure(.unexpected("Modules cannot be edited here"))
    }
    func saveModule(accountId: String, rootId: String, bugs: Bool, moduleId: String, changes: ZenTaoModuleChanges) async -> Outcome<[FormOption]> {
        .failure(.unexpected("Modules cannot be edited here"))
    }
}

/// A module as ZenTao's edit page has it, with the choices that page offers.
public struct ZenTaoModuleForm: Equatable, Sendable {
    public var id: String
    public var name: String
    /// Its short name (ZenTao's "short"); empty for none.
    public var short: String
    /// The account that owns it; empty for nobody. Only bug modules have one (`hasOwner`).
    public var owner: String
    /// The module it is in; nil at the top.
    public var parentId: String?
    public var hasOwner: Bool
    /// The people it can be given to.
    public var owners: [FormOption]
    /// The modules it can go into (not itself, nor one inside it), as paths.
    public var parents: [FormOption]

    public init(id: String, name: String, short: String = "", owner: String = "", parentId: String? = nil, hasOwner: Bool = false,
                owners: [FormOption] = [], parents: [FormOption] = []) {
        self.id = id; self.name = name; self.short = short; self.owner = owner; self.parentId = parentId
        self.hasOwner = hasOwner; self.owners = owners; self.parents = parents
    }

    /// What saving it as it now stands would send.
    public var changes: ZenTaoModuleChanges { ZenTaoModuleChanges(name: name, short: short, owner: owner, parentId: parentId) }
}

/// What an edit of a module sets: every field the edit page sends.
public struct ZenTaoModuleChanges: Equatable, Sendable {
    public var name: String
    public var short: String
    public var owner: String
    public var parentId: String?
    public init(name: String, short: String = "", owner: String = "", parentId: String? = nil) {
        self.name = name; self.short = short; self.owner = owner; self.parentId = parentId
    }
}

/// No module can be added (previews, tests).
public struct NoZenTaoModuleEditor: ZenTaoModuleEditor {
    public init() {}
    public func addModule(accountId: String, rootId: String, bugs: Bool, name: String, parentId: String?) async -> Outcome<[FormOption]> {
        .failure(.unexpected("Modules cannot be added here"))
    }
}

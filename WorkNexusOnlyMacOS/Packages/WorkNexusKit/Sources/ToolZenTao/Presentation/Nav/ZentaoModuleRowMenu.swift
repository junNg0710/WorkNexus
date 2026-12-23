/// Not in the Flutter app.
import AppKit
import CoreUI
import SwiftUI

/// The right-click menu of a module in the tree: edit it, add one inside or beside it, move it a place up or down, fold
/// the tree, copy its name or id, open it on ZenTao's site, delete it.
struct ZentaoModuleRowMenu: View {
    @Environment(\.openURL) private var openURL
    let state: ZentaoUIState
    let bugs: Bool
    let id: String
    let name: String
    /// Where a new module goes: inside the module of this id, or at the top for nil.
    let onAdd: (String?) -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onFailure: (String) -> Void

    var body: some View {
        Button(action: onEdit) { Label(appString("zentaoEditModule", "Edit module…"), systemImage: "pencil") }
        Button { onAdd(id) } label: { Label(appString("zentaoAddModuleInside", "Add a module inside…"), systemImage: "folder.badge.plus") }
        Button { onAdd(state.moduleParentId(id, bugs: bugs)) } label: {
            Label(appString("zentaoAddModuleBeside", "Add a module beside…"), systemImage: "plus.rectangle.on.folder")
        }
        Divider()
        Button { step(up: true) } label: { Label(appString("nativeAppMoveUp", "Move up"), systemImage: "arrow.up") }
            .disabled(!state.canMoveModuleStep(id, up: true, bugs: bugs))
        Button { step(up: false) } label: { Label(appString("nativeAppMoveDown", "Move down"), systemImage: "arrow.down") }
            .disabled(!state.canMoveModuleStep(id, up: false, bugs: bugs))
        Divider()
        Button { state.collapsedModules.formUnion(state.modulesWithChildren(bugs: bugs)) } label: {
            Label(appString("zentaoFoldAllModules", "Fold all modules"), systemImage: "rectangle.compress.vertical")
        }
        Button { state.collapsedModules.subtract(state.modulesWithChildren(bugs: bugs)) } label: {
            Label(appString("zentaoUnfoldAllModules", "Unfold all modules"), systemImage: "rectangle.expand.vertical")
        }
        Divider()
        Button { copy(name) } label: { Label(appString("zentaoCopyModuleName", "Copy name"), systemImage: "doc.on.doc") }
        Button { copy(id) } label: { Label(appString("copyId", "Copy ID"), systemImage: "number") }
        Button { Task { if let url = await state.moduleWebURL(id, bugs: bugs) { openURL(url) } } } label: {
            Label(appString("zentaoOpenModuleOnSite", "Open on ZenTao"), systemImage: "safari")
        }
        Divider()
        Button(role: .destructive, action: onDelete) { Label(appString("zentaoDeleteModule", "Delete module…"), systemImage: "trash") }
    }

    private func step(up: Bool) {
        Task { if let f = await state.moveModuleStep(id, up: up, bugs: bugs) { onFailure(f.message) } }
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text, forType: .string)
    }
}

import CoreDomain
import CoreUI
import SharedKit
import SwiftUI

/// Ported from: lib/tools/zentao/presentation/nav/zentao_module_tree_section.dart
/// The board's module tree in its side panel: "All modules", then the product's (bugs) or execution's (tasks)
/// modules; a pick shows only that module's tickets.
struct ZentaoModuleTreeSection: View {
    @Environment(\.appTheme) private var theme
    let state: ZentaoUIState
    /// The bug board, else the task board.
    let bugs: Bool
    /// Where a module is being added: inside the module of this id, or at the top (`ZentaoModuleAddRow.top`).
    @State private var addingIn: String?
    /// The module being dragged, and where it would land.
    @State private var dragged: String?
    @State private var dropHint: ZentaoModuleDropHint?
    /// The module asked about before it is deleted.
    @State private var deleting: ZenTaoModuleNode?
    /// The module whose edit sheet is open.
    @State private var editing: String?
    /// Why ZenTao did not delete or move a module.
    @State private var failure: String?

    var body: some View {
        let board = bugs ? state.bugBoard : state.taskBoard
        let picked = board.filter.modules
        let names = state.boardModuleNames(bugs: bugs)
        VStack(alignment: .leading, spacing: 0) {
            ZentaoModuleHeader(reloading: state.isReloadingModules(bugs: bugs), canAdd: names.value != nil,
                               onReload: { state.reloadModuleNames(bugs: bugs) }, onAdd: { addingIn = ZentaoModuleAddRow.top })
            switch names {
            case .loaded(let paths):
                let tree = ZentaoNavLogic.moduleTree(bugs: bugs, query: board.boardQuery, bugTab: state.bugTab,
                                                     leader: state.leader(bugs: bugs), names: state.memberNames, paths: paths, hideEmpty: state.hideEmptyModules,
                                                     counted: state.moduleCountsFromServer(bugs: bugs))
                ScopeEntryRow(name: appString("zentaoAllModules", "All modules"), systemImage: "square.stack.3d.up", count: tree.total,
                              selected: picked.isEmpty, onTap: { state.pickModule(nil, bugs: bugs) })
                    .zentaoModuleDropTarget(nil, dragged: $dragged, hint: $dropHint, allowed: { canDrop($0, onto: nil, $1) },
                                            onDrop: { move($0, onto: nil, $1) })
                if addingIn == ZentaoModuleAddRow.top {
                    ZentaoModuleAddRow(state: state, bugs: bugs, parentId: nil, depth: 0) { addingIn = nil }
                }
                ForEach(ZentaoNavLogic.visibleModules(tree.nodes, collapsed: state.collapsedModules), id: \.node.id) { line in
                    let node = line.node
                    // A pick of several (from the Filters popover) marks each.
                    ZentaoModuleRow(line: line, folded: state.collapsedModules.contains(node.id), selected: picked.contains(node.id),
                                    onToggle: { toggle(node.id) }) { state.pickModule(node.id, bugs: bugs) }
                        .zentaoModuleDraggable(node.id, dragged: $dragged)
                        .zentaoModuleDropTarget(node.id, dragged: $dragged, hint: $dropHint, allowed: { canDrop($0, onto: node.id, $1) },
                                                onDrop: { move($0, onto: node.id, $1) })
                        .contextMenu {
                            ZentaoModuleRowMenu(state: state, bugs: bugs, id: node.id, name: node.name,
                                                onAdd: { addingIn = $0 ?? ZentaoModuleAddRow.top }, onEdit: { editing = node.id },
                                                onDelete: { deleting = node }, onFailure: { failure = $0 })
                        }
                    if addingIn == node.id {
                        ZentaoModuleAddRow(state: state, bugs: bugs, parentId: node.id, depth: node.depth + 1) { addingIn = nil }
                    }
                }
                if tree.nodes.isEmpty, addingIn == nil { ZentaoModuleNote(text: appString("zentaoNoModules", "This product has no modules.")) }
            case .failed:
                SidebarStatusRow(label: appString("zentaoModulesUnavailable", "Couldn't load the modules"), isError: true,
                                 onRetry: { state.loadModuleNames(bugs: bugs) })
            case .loading:
                SidebarStatusRow(label: appString("zentaoModulesGroup", "Modules"), loading: true)
            }
        }
        .task(id: ZentaoNavLogic.moduleScopeKey(bugs: bugs, product: state.product, execution: state.execution)) {
            state.loadModuleNames(bugs: bugs)
        }
        .alert(appFormat("zentaoDeleteModuleTitle", "Delete module “%1$@”?", deleting?.name ?? ""),
               isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), presenting: deleting) { node in
            Button(appString("zentaoDeleteModuleConfirm", "Delete"), role: .destructive) { delete(node.id) }
            Button(appString("cancel", "Cancel"), role: .cancel) {}
        } message: { _ in
            Text(appString("zentaoDeleteModuleMessage",
                           "The modules inside it are deleted too. Its bugs and tasks move to the module it is in."))
        }
        .sheet(isPresented: Binding(get: { editing != nil }, set: { if !$0 { editing = nil } })) {
            if let editing { ZentaoModuleEditSheet(state: state, bugs: bugs, moduleId: editing) }
        }
        .alert(appString("zentaoModuleChangeFailed", "Couldn't change the modules"),
               isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
        } message: {
            Text(verbatim: failure ?? "")
        }
    }

    private func canDrop(_ id: String, onto target: String?, _ drop: ZenTaoModuleDrop) -> Bool {
        state.canDropModule(id, onto: target, drop, bugs: bugs)
    }

    private func move(_ id: String, onto target: String?, _ drop: ZenTaoModuleDrop) {
        Task { if let f = await state.moveModule(id, onto: target, drop, bugs: bugs) { failure = f.message } }
    }

    private func delete(_ id: String) {
        Task { if let f = await state.deleteModule(id, bugs: bugs) { failure = f.message } }
    }

    private func toggle(_ id: String) {
        withAnimation(.easeOut(duration: theme.motion.fast)) {
            if state.collapsedModules.contains(id) { state.collapsedModules.remove(id) } else { state.collapsedModules.insert(id) }
        }
    }
}

/// The tree's heading: its title, then "read the list again" and "add a module".
private struct ZentaoModuleHeader: View {
    @Environment(\.appTheme) private var theme
    let reloading: Bool
    let canAdd: Bool
    let onReload: () -> Void
    let onAdd: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            ScopeGroupHeader(title: appString("zentaoModulesGroup", "Modules"))
            if reloading {
                ProgressView().controlSize(.small).frame(width: theme.sizes.icon24, height: theme.sizes.icon24)
            } else if canAdd {
                ZentaoModuleHeaderButton(systemImage: "arrow.clockwise", help: appString("zentaoReloadModules", "Read the modules again"),
                                         action: onReload)
            }
            if canAdd {
                ZentaoModuleHeaderButton(systemImage: "plus", help: appString("zentaoAddModule", "Add a module"), action: onAdd)
            }
        }
    }
}

/// A small icon button of the heading (the pane is too narrow for the usual one).
private struct ZentaoModuleHeaderButton: View {
    @Environment(\.appTheme) private var theme
    @State private var hovering = false
    let systemImage: String
    let help: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage).font(.system(size: theme.sizes.icon12, weight: .medium))
                .foregroundStyle(hovering ? theme.colors.tx : theme.colors.tx2)
                .frame(width: theme.sizes.icon24, height: theme.sizes.icon24)
                .background(hovering ? theme.colors.tx.opacity(0.08) : .clear, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain).onHover { hovering = $0 }.help(help)
    }
}

/// A module of the tree, indented under its parents; empty modules read quieter, as ZenTao's own tree greys them. A
/// module with others inside has a chevron that folds them away; folded, it counts their tickets with its own.
private struct ZentaoModuleRow: View {
    @Environment(\.appTheme) private var theme
    let line: ZentaoNavLogic.ModuleLine
    let folded: Bool
    let selected: Bool
    let onToggle: () -> Void
    let onTap: () -> Void

    var body: some View {
        let node = line.node, count = folded ? line.total : node.count
        HStack(spacing: 0) {
            if line.hasChildren {
                ZentaoModuleFoldButton(folded: folded, action: onToggle)
            } else {
                Color.clear.frame(width: theme.sizes.icon16)
            }
            ScopeEntryRow(name: node.name, systemImage: node.depth == 0 ? "folder" : "arrow.turn.down.right", count: count,
                          selected: selected, onTap: onTap)
                .opacity(count == 0 && !selected ? 0.6 : 1)
        }
        .padding(.leading, theme.spacing.s12 * CGFloat(node.depth))
    }
}

/// Folds or unfolds the modules inside one.
private struct ZentaoModuleFoldButton: View {
    @Environment(\.appTheme) private var theme
    @State private var hovering = false
    let folded: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.right").font(.system(size: theme.sizes.icon12 * 0.75, weight: .semibold))
                .foregroundStyle(hovering ? theme.colors.tx : theme.colors.tx3)
                .rotationEffect(.degrees(folded ? 0 : 90))
                .frame(width: theme.sizes.icon16, height: theme.sizes.icon16)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).onHover { hovering = $0 }
        .help(folded ? appString("zentaoExpandModule", "Show the modules inside") : appString("zentaoCollapseModule", "Hide the modules inside"))
    }
}

private struct ZentaoModuleNote: View {
    @Environment(\.appTheme) private var theme
    let text: String
    var body: some View {
        Text(text).font(theme.typography.caption).foregroundStyle(theme.colors.tx3).padding(theme.spacing.s8)
    }
}

/// The side panel's foot: hide or show the modules with nothing in them.
struct ZentaoHideEmptyModulesToggle: View {
    @Environment(\.appTheme) private var theme
    let state: ZentaoUIState

    var body: some View {
        let c = theme.colors
        let hidden = state.hideEmptyModules
        HoverSurface(onTap: { state.hideEmptyModules.toggle() }, cornerRadius: 0) {
            HStack(spacing: theme.spacing.s8) {
                Image(systemName: hidden ? "eye" : "eye.slash").font(.system(size: theme.sizes.icon14)).foregroundStyle(c.tx3)
                Text(hidden ? appString("zentaoShowEmptyModules", "Show empty modules") : appString("zentaoHideEmptyModules", "Hide empty modules"))
                    .font(theme.typography.caption).foregroundStyle(c.tx2)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, theme.spacing.s12).padding(.vertical, theme.spacing.s8)
        }
        .overlay(alignment: .top) { Divider().overlay(c.line) }
    }
}

/// Not in the Flutter app.
import AppKit
import CoreUI
import SwiftUI
import UniformTypeIdentifiers

/// Where a dragged module would land, to draw it: a line above or below the module under the pointer, or that module
/// marked (inside it). `target` nil is "All modules": the top of the tree.
struct ZentaoModuleDropHint: Equatable {
    var target: String?
    var drop: ZenTaoModuleDrop
}

/// The text a module carries while dragged: other text dropped on the tree (from another app) moves nothing.
enum ZentaoModuleDragPayload {
    static let prefix = "worknexus-zentao-module:"
    static func text(_ id: String) -> String { prefix + id }
    static func id(_ text: String) -> String? { text.hasPrefix(prefix) ? String(text.dropFirst(prefix.count)) : nil }
}

extension View {
    /// The module `id` can be picked up and dragged to another place in the tree.
    func zentaoModuleDraggable(_ id: String, dragged: Binding<String?>) -> some View {
        onDrag {
            dragged.wrappedValue = id
            return NSItemProvider(object: ZentaoModuleDragPayload.text(id) as NSString)
        }
    }

    /// A dragged module can be let go on this row: above or below module `target`, or inside it (nil: "All modules",
    /// the top of the tree). Draws where it would land while it is over the row.
    func zentaoModuleDropTarget(_ target: String?, dragged: Binding<String?>, hint: Binding<ZentaoModuleDropHint?>,
                                allowed: @escaping (String, ZenTaoModuleDrop) -> Bool,
                                onDrop: @escaping (String, ZenTaoModuleDrop) -> Void) -> some View {
        modifier(ZentaoModuleDropTarget(target: target, dragged: dragged, hint: hint, allowed: allowed, onDrop: onDrop))
    }
}

private struct ZentaoModuleDropTarget: ViewModifier {
    @Environment(\.appTheme) private var theme
    let target: String?
    @Binding var dragged: String?
    @Binding var hint: ZentaoModuleDropHint?
    let allowed: (String, ZenTaoModuleDrop) -> Bool
    let onDrop: (String, ZenTaoModuleDrop) -> Void
    @State private var height: CGFloat = 1

    func body(content: Content) -> some View {
        let shown = hint.flatMap { $0.target == target ? $0.drop : nil }
        content
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            .background {
                if shown == .inside {
                    RoundedRectangle(cornerRadius: theme.radii.md).fill(theme.colors.accent.opacity(0.18))
                }
            }
            .overlay(alignment: shown == .before ? .top : .bottom) {
                if shown == .before || shown == .after {
                    Capsule().fill(theme.colors.accent).frame(height: theme.borders.thick)
                }
            }
            .onDrop(of: [.plainText], delegate: Delegate(target: target, height: height, dragged: $dragged, hint: $hint,
                                                         allowed: allowed, onDrop: onDrop))
    }

    private struct Delegate: DropDelegate {
        let target: String?
        let height: CGFloat
        @Binding var dragged: String?
        @Binding var hint: ZentaoModuleDropHint?
        let allowed: (String, ZenTaoModuleDrop) -> Bool
        let onDrop: (String, ZenTaoModuleDrop) -> Void

        /// The top and bottom thirds of a module put the dragged one above or below it; the middle, inside it.
        func drop(at info: DropInfo) -> ZenTaoModuleDrop {
            guard target != nil else { return .inside }
            let y = info.location.y / max(height, 1)
            return y < 0.3 ? .before : y > 0.7 ? .after : .inside
        }

        func validateDrop(info: DropInfo) -> Bool { dragged != nil && info.hasItemsConforming(to: [.plainText]) }

        func dropUpdated(info: DropInfo) -> DropProposal? {
            let place = drop(at: info)
            guard let id = dragged, allowed(id, place) else {
                if hint?.target == target { hint = nil }
                return DropProposal(operation: .forbidden)
            }
            let now = ZentaoModuleDropHint(target: target, drop: place)
            if hint != now { hint = now }
            return DropProposal(operation: .move)
        }

        func dropExited(info: DropInfo) { if hint?.target == target { hint = nil } }

        func performDrop(info: DropInfo) -> Bool {
            let place = drop(at: info)
            defer { hint = nil }
            guard let id = dragged, allowed(id, place), let provider = info.itemProviders(for: [.plainText]).first else {
                dragged = nil
                return false
            }
            dragged = nil
            let onDrop = onDrop
            _ = provider.loadObject(ofClass: NSString.self) { text, _ in
                // Only the module that was picked up here moves.
                guard let text = text as? String, ZentaoModuleDragPayload.id(text) == id else { return }
                DispatchQueue.main.async { onDrop(id, place) }
            }
            return true
        }
    }
}

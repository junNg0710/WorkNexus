/// Ported from: lib/features/chat/presentation/widgets/{chat_sticker_pack_bar,chat_sticker_set_buttons}.dart
import CoreUI
import SwiftUI

/// A sticker set's button in the bar.
struct ChatStickerPackCover: Identifiable, Equatable {
    var pack: String
    var title: String?
    var cover: ChatSticker?
    var removable: Bool
    /// The symbol a button without a cover shows (nil: the heart of the user's own stickers).
    var symbol: String?
    var id: String { pack }
}

/// The row of sticker sets under the grid: the user's own, imported and bundled sets, imports in progress and the "add set" button.
/// The imported and bundled sets are dragged into the order wanted: the one held follows the pointer and the others make
/// room for it (not in the Flutter app).
struct ChatStickerPackBar: View {
    @Environment(\.appTheme) private var theme
    let packs: [ChatStickerPackCover]
    /// The sets that can be dragged, in their order: the last ones of `packs`.
    let movable: [String]
    let importing: [StickerImportJob]
    let selected: String
    let onSelect: (String) -> Void
    let onImport: () -> Void
    let onRemove: (ChatStickerPackCover) -> Void
    let onReorder: ([String]) -> Void
    /// The set held and how far it was dragged.
    @State private var drag: (pack: String, x: CGFloat)?

    /// From one set's button to the next.
    private var step: CGFloat { theme.sizes.control36 + theme.spacing.s4 }

    /// Where the set held would land, among the movable ones.
    private var landing: (from: Int, to: Int)? {
        guard let drag, let from = movable.firstIndex(of: drag.pack) else { return nil }
        return (from, min(max(0, from + Int((drag.x / step).rounded())), movable.count - 1))
    }

    /// The movable sets with the one held where it would land.
    private var order: [String] {
        guard let drag, let landing else { return movable }
        return OrderStickerPacks().moving(drag.pack, to: landing.to, in: movable)
    }

    private var shown: [ChatStickerPackCover] {
        guard drag != nil else { return packs }
        let byId = Dictionary(packs.map { ($0.pack, $0) }, uniquingKeysWith: { a, _ in a })
        return packs.filter { !movable.contains($0.pack) } + order.compactMap { byId[$0] }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: theme.spacing.s4) {
                    ForEach(shown) { p in
                        PackButton(pack: p, selected: p.pack == selected) { onSelect(p.pack) }
                            .id(p.pack)
                            .offset(x: held(p.pack))
                            .zIndex(drag?.pack == p.pack ? 1 : 0)
                            .highPriorityGesture(movable.contains(p.pack) ? move(p.pack) : nil)
                            .contextMenu {
                                if p.removable {
                                    Button(role: .destructive) { onRemove(p) } label: { Label(appString("stickerPackRemove", "Remove sticker set"), systemImage: "trash") }
                                }
                            }
                        // Imports in progress follow the user's own stickers (the set with no id).
                        if p.pack.isEmpty { ForEach(importing) { ImportingChip(job: $0) } }
                    }
                    ComposerToolButton(systemImage: "plus", help: appString("stickerImportTitle", "Add a Telegram sticker set"), action: onImport)
                }
                .padding(.horizontal, theme.spacing.s8)
                // The others slide aside as the one held passes them.
                .animation(.easeOut(duration: theme.motion.base), value: order)
            }
            .onChange(of: selected) { _, new in withAnimation(.easeOut(duration: theme.motion.base)) { proxy.scrollTo(new, anchor: .center) } }
            .onAppear { proxy.scrollTo(selected, anchor: .center) }
        }
        .frame(height: theme.sizes.control36 + theme.spacing.s8)
    }

    /// The set held stays under the pointer: dragged this far, less how far its place moved.
    private func held(_ pack: String) -> CGFloat {
        guard let drag, drag.pack == pack, let landing else { return 0 }
        return drag.x - CGFloat(landing.to - landing.from) * step
    }

    /// A drag of `pack`: measured on the window, as the button itself moves under the pointer.
    private func move(_ pack: String) -> some Gesture {
        DragGesture(minimumDistance: theme.spacing.s4, coordinateSpace: .global)
            .onChanged { drag = (pack, $0.translation.width) }
            .onEnded { _ in
                let next = order
                if next != movable { onReorder(next) }
                // The set let go settles into its place.
                withAnimation(.easeOut(duration: theme.motion.fast)) { drag = nil }
            }
    }
}

private struct PackButton: View {
    @Environment(\.appTheme) private var theme
    let pack: ChatStickerPackCover
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if let cover = pack.cover { ChatStickerImage(sticker: cover).padding(theme.spacing.s4) }
                else { Image(systemName: pack.symbol ?? "heart").foregroundStyle(selected ? theme.colors.accent : theme.colors.tx2) }
            }
            .frame(width: theme.sizes.control36, height: theme.sizes.control36)
            .background(selected ? theme.colors.sel : .clear, in: RoundedRectangle(cornerRadius: theme.radii.md))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(pack.title ?? (pack.cover == nil ? appString("chatMyStickers", "My stickers") : pack.pack))
    }
}

/// A set being imported: a small spinner with its progress.
private struct ImportingChip: View {
    @Environment(\.appTheme) private var theme
    let job: StickerImportJob

    var body: some View {
        ZStack {
            Circle().stroke(theme.colors.line, lineWidth: theme.borders.thick)
            Circle().trim(from: 0, to: job.total > 0 ? Double(job.done) / Double(job.total) : 0.05)
                .stroke(theme.colors.accent, style: StrokeStyle(lineWidth: theme.borders.thick, lineCap: .round)).rotationEffect(.degrees(-90))
        }
        .frame(width: theme.sizes.icon20, height: theme.sizes.icon20)
        .frame(width: theme.sizes.control36, height: theme.sizes.control36)
        .help(appString("stickerImportRunning", "Adding “{title}” · {done}/{total}")
            .replacingOccurrences(of: "{title}", with: job.title).replacingOccurrences(of: "{done}", with: "\(job.done)")
            .replacingOccurrences(of: "{total}", with: "\(job.total)"))
    }
}

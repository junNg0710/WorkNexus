/// Not in the Flutter app.
import AppKit
import SwiftUI

/// Where the links of a text lie, taken from the layout SwiftUI drew it with.
///
/// Selectable SwiftUI text does not say which run is under the pointer. Laying the same string out again with TextKit
/// stood in for it and was right for one plain paragraph only: a message with a heading, a short blank line between
/// blocks or an emoji has lines of other heights, so further down the hand showed beside the links and not on them.
enum TextLinkRects {
    /// A stretch of a link on a line: where it lies and where it goes.
    struct Box: Equatable {
        let rect: CGRect
        let url: URL
    }

    /// The boxes of the link glyphs of `text` in `layout`, which lies at `origin`: one for each stretch of a link on a
    /// line.
    static func rects(in layout: Text.Layout, at origin: CGPoint, text: AttributedString) -> [CGRect] {
        boxes(in: layout, at: origin, text: text).map(\.rect)
    }

    /// `rects`, each with the address of its link.
    static func boxes(in layout: Text.Layout, at origin: CGPoint, text: AttributedString) -> [Box] {
        let links = linkRuns(text)
        guard !links.isEmpty else { return [] }
        let starts = paragraphStarts(text)
        var out: [Box] = []
        // A glyph's position counts from the start of its paragraph (in UTF-16 units) and goes on over a wrapped line:
        // a line that starts at or before where the last one ended begins the next paragraph. A blank paragraph is a
        // line with no glyphs.
        var paragraph = 0, begun = false
        var first: Text.Layout.CharacterIndex?, last: Text.Layout.CharacterIndex?
        for line in layout {
            let indices = line.flatMap(\.characterIndices)
            guard let low = indices.min(), let high = indices.max() else {
                if begun { paragraph += 1; begun = false }
                paragraph += 1
                continue
            }
            if begun, let last, low <= last { paragraph += 1; first = nil }
            if !begun { first = nil }
            begun = true
            last = high
            // The first glyph of a paragraph stands for its first character.
            let zero = first ?? low
            first = zero
            guard paragraph < starts.count else { break }
            let start = starts[paragraph]
            for run in line {
                var box: CGRect?, link: Int?
                func flush() {
                    if let box, let link { out.append(Box(rect: box.offsetBy(dx: origin.x, dy: origin.y), url: links[link].url)) }
                    box = nil
                }
                for glyph in run {
                    guard let index = glyph.characterIndices.first else { continue }
                    let at = start + zero.distance(to: index)
                    guard let found = links.firstIndex(where: { $0.range.contains(at) }) else { continue }
                    if found != link { flush(); link = found }
                    let rect = glyph.typographicBounds.rect
                    box = box.map { $0.union(rect) } ?? rect
                }
                flush()
            }
        }
        return out
    }

    /// The links of `text`, as ranges of UTF-16 units of its string.
    static func linkRanges(_ text: AttributedString) -> [Range<Int>] { linkRuns(text).map(\.range) }

    /// The links of `text`, as ranges of UTF-16 units of its string with their addresses.
    static func linkRuns(_ text: AttributedString) -> [(range: Range<Int>, url: URL)] {
        var out: [(range: Range<Int>, url: URL)] = [], at = 0
        for run in text.runs {
            let length = String(text[run.range].characters).utf16.count
            if let url = run.link { out.append((at..<(at + length), url)) }
            at += length
        }
        return out
    }

    /// Where each paragraph of `text` starts, in UTF-16 units of its string.
    static func paragraphStarts(_ text: AttributedString) -> [Int] {
        var out = [0], at = 0
        for unit in String(text.characters).utf16 {
            at += 1
            if unit == 10 { out.append(at) }
        }
        return out
    }
}

/// Shows the pointing hand over the links of a `Text` drawing `text`, and the usual text cursor elsewhere.
private struct LinkPointer: ViewModifier {
    /// The pointer's last place over the text, kept out of the view's state: it changes at every move.
    private final class Pointer { var place: CGPoint? }

    let text: AttributedString
    @KeptAwake private var awake
    @State private var onLink = false
    /// The pointer has been over the text: only then is its layout read.
    @State private var tracked = false
    @State private var rects: [TextLinkRects.Box] = []
    @State private var pointer = Pointer()
    /// This text, to `LinkCursorHold`.
    @State private var id = UUID()

    func body(content: Content) -> some View {
        // Reading the layout costs every text that has it read (some 0.05 ms each, measured over 300): not before the
        // pointer has come over this one.
        Group {
            if tracked {
                content.backgroundPreferenceValue(Text.LayoutKey.self) { layouts in
                    GeometryReader { proxy in
                        let found = layouts.flatMap { TextLinkRects.boxes(in: $0.layout, at: proxy[$0.origin], text: text) }
                        // The pointer may be lying still on a link when the layout first comes, or when it changes.
                        Color.clear.onChange(of: found, initial: true) { _, found in
                            rects = found
                            point(at: pointer.place, in: found)
                        }
                    }
                }
            } else {
                content
            }
        }
            .onContinuousHover(coordinateSpace: .local) { phase in
                switch phase {
                case .active(let place):
                    pointer.place = place
                    if !tracked { tracked = true }
                case .ended:
                    pointer.place = nil
                }
                point(at: pointer.place, in: rects)
            }
            .pointerStyle(onLink ? .link : nil)
            // A place kept off screen is not told the pointer left it.
            .onChange(of: awake) { _, awake in
                if !awake { pointer.place = nil; point(at: nil, in: rects) }
            }
            .onDisappear { LinkCursorHold.shared.release(id) }
    }

    /// The hand while the pointer is on a link. The text's own cursor (the I-beam) is put back at every move and every
    /// update, so the hand is held over it (`LinkCursorHold`) and not set once.
    private func point(at place: CGPoint?, in rects: [TextLinkRects.Box]) {
        let link = awake ? place.flatMap { place in rects.first { $0.rect.contains(place) }?.url } : nil
        let over = link != nil
        if over != onLink { onLink = over }
        if let link { LinkCursorHold.shared.hold(for: id, link: link) } else { LinkCursorHold.shared.release(id) }
    }
}

public extension View {
    /// The pointing hand over the links of `text`, which this view draws (only text with a link tracks the pointer at
    /// all).
    @ViewBuilder func linkPointer(_ text: AttributedString) -> some View {
        if text.runs.contains(where: { $0.link != nil }) {
            modifier(LinkPointer(text: text))
        } else {
            self
        }
    }
}

public extension AppTypography {
    /// The AppKit face of `font(size:weight:)`, for laying text out as the app draws it.
    func nsFont(size: CGFloat, weight: NSFont.Weight = .regular) -> NSFont {
        guard !family.isEmpty,
              let custom = NSFontManager.shared.font(withFamily: family, traits: weight >= .semibold ? .boldFontMask : [],
                                                     weight: 5, size: size) else {
            return family.isEmpty && monospaced ? .monospacedSystemFont(ofSize: size, weight: weight) : .systemFont(ofSize: size, weight: weight)
        }
        return custom
    }
}

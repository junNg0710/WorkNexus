import SwiftUI

/// The character itself in its room: the cell of the sheet it shows, what it says over its head, and what the pointer
/// does to it (a click, a hold, a drag). Apart from `PetView`, whose walk only moves it: a step of a walk changes where
/// this stands, and nothing in here is built again unless the frame, the bubble or the room changed (it is compared,
/// `Equatable`, by what it draws). Not in the Flutter app.
struct PetSprite: View, Equatable {
    @Environment(\.appTheme) private var theme
    @Environment(\.petTripleTap) private var tripleTap
    let director: PetDirector
    let sheet: PetSpriteSheet
    let cell: CGRect
    /// The legs of the walk under way, which the layer plays by itself; nil while it stands.
    let legs: PetWalkLegs?
    let size: CGSize
    /// The room it has beyond its own size: what a drag is measured against.
    let free: CGSize
    /// How far its bubble is moved sideways to stay inside the room (`PetView.bubbleShift`).
    let bubbleShift: CGFloat
    let movable: Bool
    let showsBubble: Bool
    let tracker: PetGazeTracker
    let onTap: (() -> Void)?
    let onMoved: ((Double, Double) -> Void)?
    let onOpenLink: ((String) -> Void)?
    @State private var taps = PetTapCounter()
    @State private var dragStart: (x: Double, y: Double)?
    @State private var hovering = false

    /// The same to draw when what it shows is the same. What a click or a drag does is left out: closures cannot be
    /// compared, and the holder's stay the same for as long as it holds this pet.
    nonisolated static func == (a: PetSprite, b: PetSprite) -> Bool {
        a.director === b.director && a.sheet.atlas === b.sheet.atlas && a.cell == b.cell && a.legs == b.legs && a.size == b.size && a.free == b.free
            && a.bubbleShift == b.bubbleShift && a.movable == b.movable && a.showsBubble == b.showsBubble && a.tracker === b.tracker
    }

    var body: some View {
        #if DEBUG
        let _ = PetWalkProbe.spriteBodies += 1
        #endif
        PetSpriteLayer(atlas: sheet.atlas, cell: cell, legs: legs, tracker: tracker)
            .frame(width: size.width, height: size.height)
            .opacity(director.mood == .offline ? 0.55 : 1)
            .contentShape(Rectangle())
            .accessibilityElement()
            .accessibilityLabel(director.status ?? "")
            .onHover { hovering = $0 }
            .overlay(alignment: .bottom) {
                // Above its head, as wide as a bubble gets; it never takes the pointer from what is under it.
                if showsBubble, let text = director.bubble(hovering: hovering) {
                    // The bubble keeps to the room (towards its middle when moved); the tail stays right above the pet.
                    VStack(spacing: -theme.borders.hairline) {
                        PetSpeechBubble(text, showsTail: false)
                            .frame(width: PetSpeechBubble.maxWidth,
                                   alignment: bubbleShift < 0 ? .trailing : (bubbleShift > 0 ? .leading : .center))
                            .offset(x: bubbleShift)
                        PetBubbleTail()
                    }
                    .offset(y: -size.height)
                    // Only a line that opens something takes the click (the tap below); any other lets it through.
                    .allowsHitTesting(director.link != nil)
                    .pointerStyle(director.link != nil ? .link : nil)
                    // Not an accessibility element: one appearing makes SwiftUI walk the window for focus whenever an
                    // accessibility client runs. What it says is the sprite's label instead.
                    .accessibilityHidden(true)
                    .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.15), value: director.bubble(hovering: hovering))
            .onTapGesture { taps.tap(needed: tripleTap?.armed()?.tapsNeeded, single: tapped, alert: { tripleTap?.run() }) }
            // Pressed and held (without moving) for the hold time: the alert, when holding is the gesture chosen.
            .simultaneousGesture(LongPressGesture(minimumDuration: tripleTap?.armed()?.holdSeconds ?? 3, maximumDistance: 6).onEnded { _ in
                if tripleTap?.armed()?.holdSeconds != nil { tripleTap?.run() }
            })
            .gesture(DragGesture(minimumDistance: 4, coordinateSpace: .named(PetView.roomSpace))
                .onChanged { drag in
                    let start = dragStart ?? (director.x(at: Date()), director.y)
                    dragStart = start
                    director.place(x: start.x + Double(drag.translation.width / free.width), y: start.y + Double(drag.translation.height / free.height))
                }
                .onEnded { _ in dragStart = nil; onMoved?(director.x, director.y) }, isEnabled: movable)
    }

    /// One click on the pet: opens what it is saying, else pokes it (and whatever the holder does on a click).
    private func tapped() {
        if let link = director.link, let onOpenLink { director.hush(); onOpenLink(link) } else { director.poke(); onTap?() }
    }
}

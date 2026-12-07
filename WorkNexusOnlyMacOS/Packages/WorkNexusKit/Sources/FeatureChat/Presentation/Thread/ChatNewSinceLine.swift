/// Not in the Flutter app.
import CoreUI
import SwiftUI

/// A wavy orange line across the list, "New" in its middle, above the first message that came in while the reader was
/// scrolled up: where the new ones start.
struct ChatNewSinceLine: View {
    @Environment(\.appTheme) private var theme
    /// Where the list puts the line when the button takes the reader to it: a little under the top, so a message or two
    /// of what came before it still shows.
    static let scrollAnchor = UnitPoint(x: 0.5, y: 0.2)

    var body: some View {
        HStack(spacing: theme.spacing.s8) {
            NewSinceWave()
            // On its own small pill: over a chat wallpaper bare text was lost.
            Text(L.newLine).font(theme.typography.label).foregroundStyle(theme.colors.orange).fixedSize()
                .padding(.horizontal, theme.spacing.s10).padding(.vertical, theme.spacing.s2)
                .background(theme.colors.panel, in: Capsule())
            NewSinceWave()
        }
        .padding(.vertical, theme.spacing.s8)
        .accessibilityElement(children: .combine)
    }
}

/// One side of the line.
private struct NewSinceWave: View {
    @Environment(\.appTheme) private var theme

    var body: some View {
        ChatWave(wavelength: theme.spacing.s10, amplitude: theme.borders.medium)
            .stroke(theme.colors.orange, style: StrokeStyle(lineWidth: theme.borders.medium, lineCap: .round))
            .frame(height: theme.spacing.s6)
    }
}

/// A sine-like wave along the middle of its rect, one quadratic curve per half wavelength.
struct ChatWave: Shape {
    var wavelength: CGFloat
    var amplitude: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let half = max(wavelength / 2, 1), mid = rect.midY
        var x = rect.minX, up = true
        path.move(to: CGPoint(x: x, y: mid))
        while x < rect.maxX {
            let end = min(x + half, rect.maxX)
            // A quadratic curve reaches half the way to its control point: twice the amplitude puts the crest at it.
            path.addQuadCurve(to: CGPoint(x: end, y: mid),
                              control: CGPoint(x: (x + end) / 2, y: mid + (up ? -2 : 2) * amplitude))
            x = end; up.toggle()
        }
        return path
    }
}

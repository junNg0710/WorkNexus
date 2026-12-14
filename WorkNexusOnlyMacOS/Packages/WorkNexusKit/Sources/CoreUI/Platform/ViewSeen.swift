/// Not in the Flutter app.
import AppKit

public extension NSView {
    /// Whether the view can be seen: in a window, and neither it nor a view around it hidden or wholly see-through.
    ///
    /// SwiftUI keeps a place that is off screen mounted, see-through and out of its own hit tests (`KeptAlive`). For an
    /// AppKit view inside that place this is a view above it with no alpha: nothing AppKit takes for hidden. Its
    /// tracking areas still get the pointer's moves, and anything that looks for a view by where it lies still finds it.
    var isSeen: Bool {
        guard window != nil else { return false }
        var view: NSView? = self
        while let current = view {
            if current.isHidden || current.alphaValue == 0 { return false }
            view = current.superview
        }
        return true
    }
}

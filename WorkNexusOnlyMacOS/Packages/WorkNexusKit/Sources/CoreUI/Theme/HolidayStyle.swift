import CoreDomain
import SwiftUI

/// Not in the Flutter app. The colours a holiday brings: its accent, one for light surfaces and one for dark, each as
/// readable there as the theme's own accent (text in it, and a white label on it), and a second colour for the
/// window's glow. What falls over the window is `HolidayEffect`.
public struct HolidayStyle: Equatable, Sendable {
    public let accentLight: UInt32
    public let accentDark: UInt32
    public let glow: UInt32

    public func accent(isDark: Bool) -> UInt32 { isDark ? accentDark : accentLight }

    public static func of(_ holiday: Holiday) -> HolidayStyle {
        switch holiday {
        // Red with the green of the tree.
        case .christmas: HolidayStyle(accentLight: 0xFFC52828, accentDark: 0xFFF05B59, glow: 0xFF2E9E57)
        // The night sky of the fireworks, and their gold.
        case .newYear: HolidayStyle(accentLight: 0xFF6D4AE0, accentDark: 0xFF917BF4, glow: 0xFFF5B301)
        // Lucky red and gold.
        case .lunarNewYear: HolidayStyle(accentLight: 0xFFC1321B, accentDark: 0xFFF45A33, glow: 0xFFF2B01E)
        case .valentine: HolidayStyle(accentLight: 0xFFC81959, accentDark: 0xFFEF5689, glow: 0xFFB06CF0)
        // Lantern light under the full moon's night.
        case .midAutumn: HolidayStyle(accentLight: 0xFFAA4C0A, accentDark: 0xFFCE7817, glow: 0xFF3B5BDB)
        // Pumpkin orange and a witch's purple.
        case .halloween: HolidayStyle(accentLight: 0xFFB83E0B, accentDark: 0xFFE56A0A, glow: 0xFF8B5CF6)
        }
    }
}

// Not in the Flutter app: what a holiday changes in the theme's colours, and what it leaves alone.
import AppKit
import CoreDomain
import SwiftUI
import XCTest
@testable import CoreUI

final class HolidayThemeTests: XCTestCase {
    private func settings(_ variant: ThemeVariant, accent: Int? = nil, followsSystem: Bool = false) -> AppSettings {
        var s = AppSettings()
        s.variant = variant; s.themeFollowsSystem = followsSystem; s.accentColorValue = accent
        return s
    }

    private func rgba(_ color: Color) -> [Int] {
        let c = NSColor(color).usingColorSpace(.sRGB) ?? .black
        return [c.redComponent, c.greenComponent, c.blueComponent, c.alphaComponent].map { Int(($0 * 255).rounded()) }
    }
    private func rgba(_ argb: UInt32, alpha: Double = 1) -> [Int] {
        [Int((argb >> 16) & 0xFF), Int((argb >> 8) & 0xFF), Int(argb & 0xFF), Int((alpha * 255).rounded())]
    }

    /// Relative luminance of an sRGB colour (WCAG).
    private func luminance(_ color: Color) -> Double {
        let c = NSColor(color).usingColorSpace(.sRGB) ?? .black
        func lin(_ v: CGFloat) -> Double { let x = Double(v); return x <= 0.03928 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
        return 0.2126 * lin(c.redComponent) + 0.7152 * lin(c.greenComponent) + 0.0722 * lin(c.blueComponent)
    }
    private func contrast(_ a: Color, _ b: Color) -> Double {
        let (x, y) = (luminance(a), luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    func testAHolidayBringsItsAccentForTheBrightnessOfTheTheme() {
        for holiday in Holiday.allCases {
            let style = HolidayStyle.of(holiday)
            let light = AppTheme(settings: settings(.light), holiday: holiday)
            XCTAssertEqual(rgba(light.colors.accent), rgba(style.accentLight), "\(holiday) on light")
            for variant in [ThemeVariant.dark, .midnight] {
                let dark = AppTheme(settings: settings(variant), holiday: holiday)
                XCTAssertEqual(rgba(dark.colors.accent), rgba(style.accentDark), "\(holiday) on \(variant)")
                XCTAssertEqual(dark.colors.variant, variant, "the rest of the palette is the theme's own")
                XCTAssertEqual(rgba(dark.colors.bg), rgba(AppPalette.of(variant).bg))
            }
            XCTAssertEqual(light.holiday, holiday)
            XCTAssertEqual(light.holidayGlow.map(rgba), rgba(style.glow))
        }
    }

    func testSelectionsFollowTheHolidaysAccent() {
        let style = HolidayStyle.of(.lunarNewYear)
        let light = AppTheme(settings: settings(.light), holiday: .lunarNewYear).colors
        XCTAssertEqual(rgba(light.sel), rgba(style.accentLight, alpha: 0.10))
        XCTAssertEqual(rgba(light.selLine), rgba(style.accentLight, alpha: 0.5))
        let dark = AppTheme(settings: settings(.dark), holiday: .lunarNewYear).colors
        XCTAssertEqual(rgba(dark.sel), rgba(style.accentDark, alpha: 0.18))
        XCTAssertEqual(rgba(dark.selLine), rgba(style.accentDark, alpha: 0.5))
    }

    func testTheUsersOwnAccentStandsAsideAndComesBack() {
        let picked = settings(.light, accent: 0xFF16A34A)
        let worn = AppTheme(settings: picked, holiday: .christmas)
        XCTAssertEqual(rgba(worn.colors.accent), rgba(HolidayStyle.of(.christmas).accentLight))
        let after = AppTheme(settings: picked, holiday: nil)
        XCTAssertEqual(rgba(after.colors.accent), rgba(0xFF16A34A), "the holiday changed nothing in the settings")
        XCTAssertNil(after.holiday)
        XCTAssertNil(after.holidayGlow)
        XCTAssertEqual(rgba(AppTheme(settings: settings(.dark)).colors.accent), rgba(AppPalette.dark.accent), "and with none picked, the theme's own")
    }

    func testTheHackerThemeKeepsItsPhosphorAndOnlyTakesTheEffect() {
        for holiday in Holiday.allCases {
            let theme = AppTheme(settings: settings(.hacker), holiday: holiday)
            XCTAssertEqual(rgba(theme.colors.accent), rgba(AppPalette.hacker.accent), "\(holiday)")
            XCTAssertEqual(rgba(theme.colors.sel), rgba(AppPalette.hacker.sel))
            XCTAssertNil(theme.holidayGlow)
            XCTAssertEqual(theme.holiday, holiday, "what falls over the window still shows")
        }
        // An accent picked by the user does show there, as before: only a holiday is kept out.
        XCTAssertEqual(rgba(AppTheme(settings: settings(.hacker, accent: 0xFF16A34A)).colors.accent), rgba(0xFF16A34A))
    }

    func testFollowingTheSystemTheHolidayTakesTheBrightnessShown() {
        let style = HolidayStyle.of(.halloween)
        let s = settings(.midnight, followsSystem: true)
        XCTAssertEqual(rgba(AppTheme(settings: s, systemIsDark: false, holiday: .halloween).colors.accent), rgba(style.accentLight))
        XCTAssertEqual(rgba(AppTheme(settings: s, systemIsDark: true, holiday: .halloween).colors.accent), rgba(style.accentDark))
        // The Hacker theme gives way to the light one by day, and the holiday's colours show there.
        let hacker = settings(.hacker, followsSystem: true)
        XCTAssertEqual(rgba(AppTheme(settings: hacker, systemIsDark: false, holiday: .halloween).colors.accent), rgba(style.accentLight))
        XCTAssertEqual(rgba(AppTheme(settings: hacker, systemIsDark: true, holiday: .halloween).colors.accent), rgba(AppPalette.hacker.accent))
    }

    /// When the particles play is not the theme's business: a theme that changes has the whole window drawn again.
    func testTheEffectsChoiceLeavesTheThemeAsItIs() {
        var s = settings(.light, accent: 0xFF16A34A)
        let before = AppTheme(settings: s, holiday: .christmas)
        s.holidayEffects = .off
        let after = AppTheme(settings: s, holiday: .christmas)
        XCTAssertEqual(rgba(after.colors.accent), rgba(before.colors.accent))
        XCTAssertEqual(rgba(after.colors.sel), rgba(before.colors.sel))
        XCTAssertEqual(after.holiday, before.holiday)
        XCTAssertEqual(after.holidayGlow.map(rgba), before.holidayGlow.map(rgba))
        XCTAssertFalse(Mirror(reflecting: after).children.contains { $0.label == "holidayEffects" })
    }

    /// Links, the selected tab and the filled buttons are in the accent: a holiday may not make them harder to read
    /// than the theme's own accent does.
    func testAHolidaysAccentReadsAsWellAsTheThemesOwn() {
        for variant in [ThemeVariant.light, .dark, .midnight] {
            let own = AppPalette.of(variant)
            for holiday in Holiday.allCases {
                let p = AppTheme(settings: settings(variant), holiday: holiday).colors
                for (name, surface) in [("bg", p.bg), ("panel", p.panel), ("panel2", p.panel2), ("card", p.card)] {
                    XCTAssertGreaterThanOrEqual(contrast(p.accent, surface), min(4.5, contrast(own.accent, surface) - 0.1),
                                                "\(holiday) text on \(variant) \(name)")
                }
                XCTAssertGreaterThanOrEqual(contrast(p.accentTx, p.accent), contrast(own.accentTx, own.accent) - 0.05,
                                            "\(holiday) label of a filled button on \(variant)")
            }
        }
    }

    func testEveryHolidayHasColoursOfItsOwn() {
        let styles = Holiday.allCases.map(HolidayStyle.of)
        XCTAssertEqual(Set(styles.map(\.accentLight)).count, styles.count)
        XCTAssertEqual(Set(styles.map(\.accentDark)).count, styles.count)
        for style in styles {
            XCTAssertNotEqual(style.glow, style.accentLight, "the second glow is a second colour")
            XCTAssertEqual(style.accentLight >> 24, 0xFF); XCTAssertEqual(style.accentDark >> 24, 0xFF); XCTAssertEqual(style.glow >> 24, 0xFF)
        }
    }
}

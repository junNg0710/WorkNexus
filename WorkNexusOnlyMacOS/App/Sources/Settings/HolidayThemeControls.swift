import CoreDomain
import CoreUI
import SharedKit
import SwiftUI

/// Not in the Flutter app. The holiday theme: which one the app wears (the calendar's own, none, or one picked whatever
/// the date) and when it lets its snow, petals or lanterns go over the window.
struct HolidayThemeControls: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let shell: ShellModel

    var body: some View {
        let s = shell.settings
        SettingsRow(label: appString("holidayTheme", "Holiday theme"), hint: Self.hint(for: s.holidayTheme, worn: shell.holiday, on: theme)) {
            AppDropdown(value: s.holidayTheme, values: HolidayThemeChoice.all, labelOf: Self.label) { choice in
                shell.updateSettings { $0.holidayTheme = choice }
            }
        }
        SettingsRow(label: appString("holidayEffects", "Holiday effects"), hint: Self.effectsHint(reduceMotion: reduceMotion)) {
            SettingsSegmented(values: [(.off, appString("holidayOff", "Off")), (.whenActive, appString("holidayEffectsActive", "When active")),
                                       (.always, appString("holidayEffectsAlways", "Always"))] as [(HolidayEffects, String)],
                              value: s.holidayEffects) { mode in shell.updateSettings { $0.holidayEffects = mode } }
        }
    }

    /// What the effects are, or why none shows although they are on: the system asked for less motion or is saving power.
    static func effectsHint(reduceMotion: Bool, lowPower: Bool = ProcessInfo.processInfo.isLowPowerModeEnabled) -> String {
        if reduceMotion { return appString("holidayEffectsPausedMotion", "Paused: Reduce Motion is on in System Settings.") }
        if lowPower { return appString("holidayEffectsPausedPower", "Paused in Low Power Mode.") }
        return appString("holidayEffectsHint", "Snow, petals, confetti or lanterns over the window. \"Always\" keeps them moving behind other apps and uses a little more power.")
    }

    static func label(_ choice: HolidayThemeChoice) -> String {
        switch choice {
        case .auto: appString("holidayAuto", "Automatic")
        case .off: appString("holidayOff", "Off")
        case .always(let holiday): name(holiday)
        }
    }

    static func name(_ holiday: Holiday) -> String {
        switch holiday {
        case .christmas: appString("holidayChristmas", "Christmas")
        case .newYear: appString("holidayNewYear", "New Year")
        case .lunarNewYear: appString("holidayLunarNewYear", "Lunar New Year")
        case .valentine: appString("holidayValentine", "Valentine's Day")
        case .midAutumn: appString("holidayMidAutumn", "Mid-Autumn Festival")
        case .halloween: appString("holidayHalloween", "Halloween")
        }
    }

    /// What the row says under its label: what a worn holiday does to the colours (and which one it is, when the
    /// calendar picked it), else what "Automatic" follows.
    static func hint(for choice: HolidayThemeChoice, worn: Holiday?, on theme: AppTheme) -> String? {
        if let worn {
            let what = theme.holidayGlow == nil
                ? appString("holidayThemeHintHacker", "The Hacker theme keeps its own colors: only the effects show.")
                : appString("holidayThemeHintWorn", "Its colors stand in for your primary color for now.")
            guard choice == .auto else { return what }
            return appString("holidayThemeHintNow", "Showing now: {holiday}. {what}")
                .replacingOccurrences(of: "{holiday}", with: name(worn)).replacingOccurrences(of: "{what}", with: what)
        }
        return choice == .auto
            ? appString("holidayThemeHintAuto", "Follows the calendar: Christmas, New Year, Lunar New Year, Valentine's Day, Mid-Autumn Festival, Halloween.")
            : nil
    }
}

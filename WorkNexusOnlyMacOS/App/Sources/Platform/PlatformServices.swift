import AppKit
import CoreDomain
import CoreUI
import Foundation
import SharedKit

/// The desktop integrations of lib/core/platform/**: tray item + close-to-tray, window placement, custom app icon / name,
/// and the "user came back" counter. In demo mode only the counter runs (no tray item, no saved window frame).
@MainActor
final class PlatformServices {
    let isDemo: Bool
    let lifecycle = CloseToTrayLifecycle()
    let placement = WindowPlacementRecorder()
    let iconService: AppIconService
    let nameService: AppNameService
    let resume = AppResumeCounter()
    private var attachedWindow: NSWindow?

    init(isDemo: Bool) {
        self.isDemo = isDemo
        let life = lifecycle
        iconService = AppIconService(onApply: { image in life.setTrayIcon(image) })
        nameService = AppNameService(setTrayToolTip: { name in life.setTrayToolTip(name) })
    }

    func start(shell: ShellModel) {
        iconService.reapply()
        nameService.apply()
        // Coming back to the app refreshes the ticket open in the detail panel (merged / closed elsewhere meanwhile).
        observeChanges({ [resume] in resume.count }) { _ in
            guard let id = shell.nav.openTicketId, let ticket = shell.detail.tickets[id] else { return }
            Task { _ = await shell.services.ticketDetail.refresh(ticket: ticket) }
        }
        // The tray menu follows the language picker (it is a native menu: nothing rebuilds it by itself).
        observeChanges({ shell.settings.localeCode }) { [lifecycle] code in
            AppLanguage.apply(code)
            lifecycle.updateStrings(Self.trayStrings)
            lifecycle.setTrayToggle(Self.petToggle(shell))
            lifecycle.setTrayExtras(Self.privacyItems(shell))
        }
        // The mouse wheel in a chat glides, and as far a turn, as Settings › Chat says.
        let wheel: @MainActor () -> Void = {
            SmoothWheelScroll.shared.isOn = shell.settings.chatSmoothWheel
            SmoothWheelScroll.shared.travel = CGFloat(shell.settings.chatWheelTravel)
        }
        wheel()
        observeChanges({ [shell.settings.chatSmoothWheel ? 1 : 0, shell.settings.chatWheelTravel] }) { _ in wheel() }
        // "Show the pet" / "Hide the pet" in the tray menu, following the setting (also when it changes in Settings).
        lifecycle.setTrayToggle(Self.petToggle(shell))
        observeChanges({ shell.settings.showPet }) { [lifecycle] _ in lifecycle.setTrayToggle(Self.petToggle(shell)) }
        // The privacy switches in the tray menu, at hand without opening the window; they follow Settings too.
        lifecycle.setTrayExtras(Self.privacyItems(shell))
        observeChanges({ [shell.settings.chatPrivacy.enabled, shell.settings.chatPrivacy.hidePreviews, shell.settings.chatPrivacy.hideIdentities,
                          shell.settings.chatPrivacy.hideMessages, shell.settings.chatSendTypingStatus] }) { [lifecycle] _ in
            lifecycle.setTrayExtras(Self.privacyItems(shell))
        }
    }

    /// The tray's privacy items: the privacy mode in one click, then a submenu with the parts it hides (as in Settings,
    /// only while it is on) and whether peers see the user typing.
    static func privacyItems(_ shell: ShellModel) -> [StatusItemToggle] {
        let p = shell.settings.chatPrivacy
        let mode = StatusItemToggle(title: appString("chatPrivacyMode", "Privacy mode"), systemImage: "eye.slash", isOn: p.enabled) {
            shell.updateSettings { $0.chatPrivacy.enabled.toggle() }
        }
        let options = StatusItemToggle(title: appString("chatPrivacyOptions", "Privacy options"), systemImage: "hand.raised", children: [
            StatusItemToggle(title: appString("chatHidePreviews", "Hide message previews"), isOn: p.hidePreviews, isEnabled: p.enabled) {
                shell.updateSettings { $0.chatPrivacy.hidePreviews.toggle() }
            },
            StatusItemToggle(title: appString("chatHideIdentities", "Hide chat names and avatars"), isOn: p.hideIdentities, isEnabled: p.enabled) {
                shell.updateSettings { $0.chatPrivacy.hideIdentities.toggle() }
            },
            StatusItemToggle(title: appString("chatHideMessages", "Fade out messages"), isOn: p.hideMessages, isEnabled: p.enabled) {
                shell.updateSettings { $0.chatPrivacy.hideMessages.toggle() }
            },
            StatusItemToggle(title: appString("chatSendTypingStatus", "Show when I'm typing"), isOn: shell.settings.chatSendTypingStatus,
                             dividerBefore: true) {
                shell.updateSettings { $0.chatSendTypingStatus.toggle() }
            },
        ])
        return [mode, options]
    }

    /// The tray item that shows or hides the pet, wherever it stands (in the window or on the desktop).
    static func petToggle(_ shell: ShellModel) -> StatusItemToggle {
        let shown = shell.settings.showPet
        return StatusItemToggle(title: shown ? appString("petHide", "Hide the pet") : appString("showPet", "Show the pet"),
                                systemImage: "pawprint") { shell.updateSettings { $0.showPet.toggle() } }
    }

    /// The tray menu's labels in the language in use.
    static var trayStrings: StatusItemStrings {
        StatusItemStrings(openApp: appString("trayOpenApp", "Open WorkNexus"), quitApp: appString("trayQuitApp", "Quit WorkNexus"))
    }

    /// Called once the window exists: restores and records its frame and installs the tray item.
    func attach(window: NSWindow) {
        guard !isDemo, attachedWindow !== window else { return }
        attachedWindow = window
        placement.attach(to: window)
        lifecycle.initialize(window: window, strings: Self.trayStrings)
        nameService.apply()
    }

    /// A Dock click while the window is hidden (closed to the tray): brings that window back. False when this app has no
    /// hidden window to bring (demo runs, before the window attached), so the system's own reopen goes ahead.
    /// The app's window is on screen (not closed to the tray, not in the Dock).
    var windowIsShown: Bool { attachedWindow.map { $0.isVisible && !$0.isMiniaturized } ?? false }

    func reopenWindow() -> Bool {
        guard let window = attachedWindow else { return false }
        if window.isMiniaturized { window.deminiaturize(nil) }
        lifecycle.open()
        return true
    }
}

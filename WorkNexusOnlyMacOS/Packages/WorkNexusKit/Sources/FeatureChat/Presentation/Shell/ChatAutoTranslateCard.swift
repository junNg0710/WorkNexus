/// Not in the Flutter app.
import CoreDomain
import CoreUI
import SwiftUI

/// In the chat's info: whether this chat translates its messages on its own, into which language, whether the messages
/// the user sent are translated too and whether those sent before it was turned on are (neither unless they turn it on).
/// Kept for this chat alone (`ChatAutoTranslate`). Shown only where translating is wired.
struct ChatAutoTranslateCard: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.chatServices) private var services
    @Environment(\.chatSettings) private var settings
    let chat: ChatConversation

    var body: some View {
        if let services, let save = services.setAutoTranslate, services.translator != nil, services.translations != nil {
            let rule = settings.autoTranslate(chat)
            ChatSettingsCard {
                ChatSwitchRow(label: shellString("chatAutoTranslate", "Auto-translate"),
                              hint: shellString("chatAutoTranslateHint", "Translates the messages of this chat from the moment it is turned on"),
                              isOn: Binding(get: { rule != nil }, set: { turn($0, services, save) }))
                if let rule {
                    let change = { (edit: (inout ChatAutoTranslate) -> Void) in
                        var next = rule
                        edit(&next)
                        save(chat.accountId, chat.gid, next)
                    }
                    ChatAutoTranslateLanguageRow(languages: services.aiLanguages, code: rule.lang) { code in change { $0.lang = code } }
                    ChatSwitchRow(label: shellString("chatAutoTranslateOwn", "Translate my messages too"),
                                  hint: shellString("chatAutoTranslateOwnHint", "The messages you send are translated as well"),
                                  isOn: Binding(get: { rule.own }, set: { on in change { $0.own = on } }))
                    ChatSwitchRow(label: shellString("chatAutoTranslateOld", "Translate earlier messages too"),
                                  hint: shellString("chatAutoTranslateOldHint", "Messages sent before auto-translate was turned on are translated as well"),
                                  isOn: Binding(get: { rule.old }, set: { on in change { $0.old = on } }))
                }
            }
            .padding(.bottom, theme.spacing.s8)
        }
    }

    private func turn(_ on: Bool, _ services: ChatServices, _ save: @escaping @Sendable (String, String, ChatAutoTranslate?) -> Void) {
        guard on else { save(chat.accountId, chat.gid, nil); return }
        let chat = chat, lang = settings.translationLang
        Task { @MainActor in
            // Translating is not set up: the host says how, and the switch stays off.
            if let ready = services.ensureTranslatorReady, !(await ready()) { return }
            // From now on: what was sent earlier stays as it is unless the user asks for it.
            save(chat.accountId, chat.gid, ChatAutoTranslate(lang: lang, since: Date()))
        }
    }
}

/// The language the chat is translated into: its flag and name, and a menu of the others.
private struct ChatAutoTranslateLanguageRow: View {
    @Environment(\.appTheme) private var theme
    let languages: [ChatAiLanguage]
    let code: String
    let onPick: (String) -> Void

    var body: some View {
        let shown = languages.first { $0.code == code }
        HStack(spacing: theme.spacing.s12) {
            Text(shellString("chatAutoTranslateInto", "Translate into")).font(theme.typography.bodyStrong).foregroundStyle(theme.colors.tx)
            Spacer(minLength: 0)
            AppMenuButton(help: shellString("chatAutoTranslateInto", "Translate into"), items: {
                languages.map { lang in AppNativeMenu.Item("\(lang.flag)  \(lang.nativeName)", checked: lang.code == code) { onPick(lang.code) } }
            }) {
                HStack(spacing: theme.spacing.s4) {
                    Text(verbatim: shown.map { "\($0.flag)  \($0.nativeName)" } ?? code).font(theme.typography.body).foregroundStyle(theme.colors.tx)
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: theme.sizes.icon12)).foregroundStyle(theme.colors.tx3)
                }
                .padding(.horizontal, theme.spacing.s8).padding(.vertical, theme.spacing.s4)
                .background(theme.colors.panel2, in: RoundedRectangle(cornerRadius: theme.radii.md))
            }
            .fixedSize()
        }
        .padding(.horizontal, theme.spacing.s16).padding(.vertical, theme.spacing.s10)
    }
}

/// Not in the Flutter app.
import CoreDomain
import CoreUI
import SwiftUI

/// In the chat's info: whether what the user sends to this chat from this Mac is taken back on its own, a little
/// before the server stops taking messages back (`ChatAutoRetract`). Kept for this chat alone. Not for the user's own
/// notes, where there is no one to take a message back from.
struct ChatAutoRetractCard: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.chatServices) private var services
    @Environment(\.chatSettings) private var settings
    let chat: ChatConversation

    var body: some View {
        if let save = services?.setAutoRetract, !chat.isMyCloud {
            ChatSettingsCard {
                ChatSwitchRow(label: shellString("chatAutoRetract", "Retract my messages automatically"),
                              hint: shellString("chatAutoRetractHint", "Messages you send to this chat from this Mac are retracted 1 minute 50 seconds after they are sent. Others may have read them by then."),
                              isOn: Binding(get: { settings.autoRetract(chat) }, set: { save(chat.accountId, chat.gid, $0) }))
            }
            .padding(.bottom, theme.spacing.s8)
        }
    }
}

import CoreDomain
import CoreUI
import SwiftUI

/// The right-click menu of a chat in the list, as in ZenTao's own client: pin, mute and, for a group, what its owner and
/// admins may change; then ownership, files, dismissing; then leaving and taking it off the recent list. Each group item
/// shows only for those the server lets do it (`ChatGroupRights`). Not offered: ZenTao's "Merge chat groups", which the
/// chat server's API (xxd) has no call for.
/// Not in the Flutter app, which has only pin, mute and category.
struct ConversationRowMenu: View {
    let model: ChatShellModel
    let chat: ChatConversation

    var body: some View {
        let group = chat.type != .one2one
        let rights = group ? model.groupRights(chat) : ChatGroupRights()
        Button { model.setStarred(chat, !chat.starred) } label: {
            Label(chat.starred ? shellString("chatUnpinChat", "Unpin chat") : shellString("chatPinChat", "Pin chat"),
                  systemImage: chat.starred ? "pin.slash" : "pin")
        }
        Button { model.setMuted(chat, !chat.muted) } label: {
            Label(chat.muted ? shellString("chatUnmuteChat", "Unmute chat") : shellString("chatMuteChat", "Mute chat"),
                  systemImage: chat.muted ? "bell" : "bell.slash")
        }
        if rights.rename {
            Button { model.groupDialog = .rename(chat) } label: {
                Label(shellString("chatRenameGroup", "Rename group"), systemImage: "pencil")
            }
        }
        if rights.editSettings {
            Button { model.groupDialog = .settings(chat) } label: {
                Label(shellString("chatGroupSettings", "Group settings"), systemImage: "gearshape")
            }
        }
        // Owner and admins change the picture, as in the chat info.
        if group, PinChatMessage(model.repository).canPin(chat, selfUserId: model.selfUserId, selfAccount: model.chatSelfAccount) {
            Button { model.groupAvatarChat = chat } label: {
                Label(shellString("chatChangeGroupAvatar", "Change group picture"), systemImage: "camera")
            }
        }
        Button { model.groupDialog = .category(chat) } label: {
            Label(shellString("chatSetCategory", "Category…"), systemImage: "folder.badge.plus")
        }
        Divider()
        // The new owner is picked from the members, whose "…" menu has "Make group owner" for the owner.
        if rights.manageAdmins {
            Button { model.open(chat.gid, panel: .members) } label: {
                Label(shellString("chatTransferOwnership", "Transfer ownership…"), systemImage: "crown")
            }
        }
        Button { model.open(chat.gid, panel: .files) } label: {
            Label(shellString("chatFiles", "Files"), systemImage: "doc")
        }
        if rights.dismiss {
            Button(role: .destructive) { model.groupDialog = .exit(chat, dismiss: true) } label: {
                Label(shellString("chatDismissGroup", "Dismiss group"), systemImage: "trash")
            }
        }
        Divider()
        if rights.leave {
            Button(role: .destructive) { model.groupDialog = .exit(chat, dismiss: false) } label: {
                Label(shellString("chatLeaveGroup", "Leave group"), systemImage: "rectangle.portrait.and.arrow.right")
            }
        }
        Button { model.removeFromRecent(chat) } label: {
            Label(shellString("chatRemoveFromRecent", "Remove from recent chats for now"), systemImage: "eye.slash")
        }
    }
}

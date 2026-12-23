/// Not in the Flutter app.
import CoreDomain
import Foundation

/// Changing a message just sent. xxd cannot change a message, so the change goes as taking the message back and sending
/// the new text at once. The server takes back only the last two minutes' messages (`RetractMessage.window`).
extension ChatComposerController {
    /// `state.editing` changed: the message's text takes the input's place. What was typed comes back once the change is
    /// sent or dropped.
    func editingChanged(_ message: ChatMessage?) {
        guard let message, let text = message.content.asText?.text, editingGid != message.gid else { return }
        if editingGid == nil { draftBeforeEdit = model.isBlank ? nil : model.messageText }
        editingGid = message.gid
        model.clear()
        insertMessageText(text)
    }

    /// Drops the change: the message stays as it was, and the input as it was before.
    func cancelEdit() {
        state.editing = nil
        state.replyDraft = nil
        editingGid = nil
        model.clear()
        restoreDraftBeforeEdit()
    }

    /// Sends the change: takes `edited` back, then sends the input as usual. Nothing goes when nothing changed. When it
    /// can no longer be taken back, nothing is sent and the text stays in the input, to send as a new message.
    func sendEdit(_ edited: ChatMessage) {
        guard !editSending, let chat = services?.chat else { return }
        let unchanged = model.messageText == (edited.content.asText?.text ?? "") && state.stagedFiles.isEmpty
            && state.replyDraft?.serverId == edited.replyToId
        if unchanged || (model.isBlank && state.stagedFiles.isEmpty) { cancelEdit(); return }
        editSending = true
        Task {
            let result = await RetractMessage(chat)(edited)
            editSending = false
            state.editing = nil
            editingGid = nil
            guard case .success = result else { draftBeforeEdit = nil; error = L.editTooLate; return }
            error = nil
            send()
            restoreDraftBeforeEdit()
        }
    }

    private func restoreDraftBeforeEdit() {
        let kept = draftBeforeEdit
        draftBeforeEdit = nil
        if let kept { insertMessageText(kept) } else { model.requestFocus() }
        keepDraft()
    }
}

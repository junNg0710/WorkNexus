/// Not in the Flutter app.
import Foundation

/// The new-messages line (`newSince`): above the first message the reader missed while scrolled up, or the first unread
/// one of a chat that comes on screen; gone when they leave the chat or have been at the newest message a while.
extension MessageTimelineModel {
    /// How long the new-messages line stays once the reader is back at the newest message.
    static var newSinceStays: Duration = .seconds(10)

    /// The chat came on screen with unread messages (`ChatThreadState.unreadOnArrival`): the new-messages line goes above
    /// the first of them, counted back from the newest (the reader's own messages are never unread). Tried again as more
    /// messages come in while the first unread one is not loaded yet; not in a window jumped to.
    func markUnread() {
        let count = state.unreadOnArrival
        guard count > 0, state.isOnScreen, !window.isAround else { return }
        let selfId = state.selfUserId
        var left = count
        for m in messages.reversed() where !m.isMine && m.senderId != selfId {
            left -= 1
            if left == 0 { state.unreadOnArrival = 0; newSince = m.gid; timeNewSince(); return }
        }
    }

    /// The new-messages line goes: the reader left the chat (another chat, another place).
    func dropNewSince() {
        newSinceTimer?.cancel()
        newSince = nil
        state.unreadOnArrival = 0
    }

    /// Back at the newest message with the line showing: it goes after `newSinceStays`, unless they scroll up again first.
    func timeNewSince() {
        newSinceTimer?.cancel()
        guard !away, let line = newSince else { return }
        newSinceTimer = Task { [weak self] in
            try? await Task.sleep(for: Self.newSinceStays)
            guard let self, !Task.isCancelled, !self.away, self.newSince == line else { return }
            self.newSince = nil
        }
    }
}

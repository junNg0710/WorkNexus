import AppKit
import CoreGraphics
import Foundation

/// Chats built ahead of a visit. Opening a chat builds its header, input and a screenful of messages - on a real account
/// some 150 ms over three or four late frames - where going to a chat already built costs a fraction of that. So while
/// nobody is typing, scrolling or clicking, the chats most likely to be opened next are built behind the one on screen,
/// one at a time: the unread ones first, then down the list.
///
/// Once every place is taken by a chat the user went to, building ahead used to stop for the rest of the session: every
/// chat opened after that was built on its click. An unread chat is now still built ahead - it takes the place of the
/// chat shown longest ago, the one its click would have dropped anyway.
extension ChatShellModel {
    /// How many chats are kept built ahead of a visit at a time, and how many when each takes the place of a chat the
    /// user went to.
    static let warmAhead = 3
    static let warmAheadWhenFull = 2
    /// How long the list is left alone after a chat is picked (and between two chats built).
    static var warmPause: Duration = .milliseconds(1500)
    /// How long the keyboard, the wheel and the buttons must have been still.
    static let warmQuiet: TimeInterval = 0.8

    /// The chat to build next: unread ones first, then in the order of the list; none while the user is searching the
    /// list, or when enough are built ahead already. With no place free, only a chat with something unread that is not
    /// muted - the next one likely to be clicked - and only while a kept chat can make way for it.
    var nextToWarm: String? {
        let full = openThreads.count >= Self.openThreadLimit
        guard !isSearching, openThreads.filter({ !$0.wasOpened }).count < (full ? Self.warmAheadWhenFull : Self.warmAhead),
              !full || chatToMakeWay != nil else { return nil }
        let kept = Set(openThreads.map(\.state.chatGid))
        let chats = listed.map(\.chat).filter { !kept.contains($0.gid) }
        if full { return chats.first { $0.unreadCount > 0 && !$0.muted }?.gid }
        return (chats.first { $0.unreadCount > 0 } ?? chats.first)?.gid
    }

    /// The kept chat that makes way for one built ahead when no place is free: the one shown longest ago. Never the
    /// chat on screen, one built ahead and not visited yet, or one with something unsent in it.
    var chatToMakeWay: ChatThreadSession? {
        openThreads.first { $0.wasOpened && $0 !== thread && !$0.holdsUnsentWork }
    }

    /// Starts over after each chat picked: the chats are built only once the user has stopped. A run that finds
    /// nothing left to build ends, and the chat list changing starts another (`apply(conversations:)`): a message
    /// arriving in a chat that is not kept gets it built before the click.
    func scheduleWarming(isQuiet: @escaping @MainActor () -> Bool = { UserQuiet.forAtLeast(ChatShellModel.warmQuiet) }) {
        warming?.cancel()
        warmingRun += 1
        let run = warmingRun
        warming = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.warmPause)
                guard let self, !Task.isCancelled else { return }
                guard isQuiet() else { continue }
                guard let gid = nextToWarm, warm(gid) else { break }
            }
            if let self, warmingRun == run, !Task.isCancelled { warming = nil }
        }
    }
}

/// Whether the user has left the keyboard, the wheel and the mouse buttons alone for a while (moving the pointer does
/// not count: building a chat behind the one being read is not seen then) - or is working in another app.
@MainActor
enum UserQuiet {
    static func forAtLeast(_ seconds: TimeInterval) -> Bool {
        guard NSApp?.isActive ?? false else { return true }
        let kinds: [CGEventType] = [.keyDown, .scrollWheel, .leftMouseDown, .leftMouseDragged, .rightMouseDown]
        return kinds.allSatisfy { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) >= seconds }
    }
}

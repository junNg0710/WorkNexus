/// Ported from: lib/features/chat/presentation/providers/chat_composer_draft_provider.dart (+ the staged files staying with
/// their chat, chat_staged_files_provider.dart)
import Foundation
import Observation

/// What a composer held when it went away: the text with its mentions and caret, and the files waiting above it.
struct ChatComposerDraft: Equatable {
    var text: String
    var mentions: [ChatTextMention]
    var selection: NSRange
    var staged: [StagedFile]

    var isEmpty: Bool { text.isEmpty && staged.isEmpty }
}

/// Each composer's unsent draft, for as long as the app runs. The chat pane is built anew for every chat opened, so what was
/// typed (or pasted / dropped and not sent yet) was lost on switching to another chat and back. Keyed by account, chat and,
/// for a reply thread's composer, its root.
///
/// The chat list shows a chat's draft once the chat is left (`listed`). Only that part is observed, and it changes when a
/// chat is left, not on every key typed: the rows of the list are not asked again while you write.
@MainActor @Observable
final class ChatComposerDrafts {
    static let shared = ChatComposerDrafts()
    @ObservationIgnored private var drafts: [String: ChatComposerDraft] = [:]
    /// The line the chat list shows for a chat left with something unsent, by the key of its own composer.
    private(set) var listed: [String: String] = [:]

    static func key(accountId: String, chatGid: String, threadRootId: Int?) -> String {
        "\(accountId)|\(chatGid)|\(threadRootId.map(String.init) ?? "-")"
    }

    func draft(_ key: String) -> ChatComposerDraft? { drafts[key] }

    /// Keeps `draft` for `key`; an empty one is forgotten, in the list too.
    func save(_ draft: ChatComposerDraft, for key: String) {
        drafts[key] = draft.isEmpty ? nil : draft
        if draft.isEmpty, listed[key] != nil { listed[key] = nil }
    }

    /// The chat of `key` was left: its row in the list now says what waits there.
    func showInList(_ key: String) {
        let line = drafts[key].flatMap(Self.line)
        if listed[key] != line { listed[key] = line }
    }

    /// What the list shows for a chat's own composer (not a reply thread's); nil with nothing unsent.
    func listLine(accountId: String, chatGid: String) -> String? {
        listed[Self.key(accountId: accountId, chatGid: chatGid, threadRootId: nil)]
    }

    /// A draft on one line: its text, else the names of the files waiting to be sent. Nil when it is only blanks.
    static func line(_ draft: ChatComposerDraft) -> String? {
        let text = draft.text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        if !text.isEmpty { return String(text.prefix(lineLimit)) }
        let files = draft.staged.map(\.name).joined(separator: ", ")
        return files.isEmpty ? nil : String(files.prefix(lineLimit))
    }

    /// A row shows a few dozen characters; the rest of a long draft is not carried around.
    private static let lineLimit = 200
}

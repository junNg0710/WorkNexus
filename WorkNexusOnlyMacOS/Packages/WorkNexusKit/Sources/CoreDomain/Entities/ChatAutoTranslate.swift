/// Not in the Flutter app.
import Foundation

/// A chat whose messages are translated as they are shown: into `lang` (a translation language's code), the user's own
/// messages too with `own`, and only those sent since it was turned on (`since`) unless `old` says the earlier ones too.
/// A chat with no such rule translates only what the user asks it to.
public struct ChatAutoTranslate: Codable, Equatable, Hashable, Sendable {
    public var lang: String
    /// Whether the messages the user sent are translated as well; off unless they turn it on.
    public var own = false
    /// When it was turned on: earlier messages are left as they are, unless `old`. Nil: no such limit.
    public var since: Date?
    /// Whether the messages sent before it was turned on are translated as well; off unless the user turns it on.
    public var old = false

    public init(lang: String, own: Bool = false, since: Date? = nil, old: Bool = false) {
        self.lang = lang; self.own = own; self.since = since; self.old = old
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        lang = c.value(.lang, default: "")
        own = c.value(.own, default: false)
        since = c.value(.since, default: nil)
        old = c.value(.old, default: false)
    }

    /// What a chat's rule is kept under: the chat of one account (two accounts can be in chats of the same id).
    public static func key(accountId: String, chatGid: String) -> String { "\(accountId)|\(chatGid)" }
}

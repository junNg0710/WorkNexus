/// Not in the Flutter app.
import Foundation

/// Taking the user's own messages back on its own, in the chats set to (`AppSettings.chatAutoRetract`): what is sent
/// from this Mac to such a chat is taken back `delay` after it was delivered. The chat server takes back only the last
/// two minutes' messages, so the delay stays ten seconds inside that; a message whose turn comes while chat is offline
/// is tried again every `retryEvery` until `lastTry`, then given up and told to the user.
public enum ChatAutoRetract {
    /// How long a message stays in the chat before it is taken back.
    public static let delay: TimeInterval = 110
    /// How long after it was delivered a message is still tried: just inside the server's two minutes.
    public static let lastTry: TimeInterval = 118
    public static let retryEvery: TimeInterval = 2

    /// What a chat's setting is kept under: the chat of one account (two accounts can be in chats of the same id).
    public static func key(accountId: String, chatGid: String) -> String { "\(accountId)|\(chatGid)" }
}

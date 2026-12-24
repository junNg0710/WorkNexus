import CoreDomain
import SwiftUI

/// The `AppSettings` fields chat reads (the host injects them with `.chatSettings(_:)` whenever settings change).
/// Ported from: lib/core/settings/{app_settings,chat_appearance}.dart (chat* fields)
public struct ChatSettings: Equatable, Sendable {
    public var appearance: ChatAppearance = .worknexus
    public var primaryBubbles = false
    public var wallpaper = "pattern"
    public var wallpaperDim: Double = 0.2
    public var sendMarkdown = false
    public var notifications = true
    public var notifyWhileViewing = true
    public var sendTypingStatus = true
    public var reactions = false
    public var cacheLimitMb = 2048
    public var autoDownloadVideos = true
    public var autoDownloadVideoMb = 20
    public var textScale: Double = 1
    public var stickerSuggestions = true
    /// Whose voice the ✨ reply ideas take.
    public var replyRole = ChatReplyRole.auto
    public var translationLang = "vi"
    public var translationModel = ""
    /// The chats that translate their messages on their own, by `ChatAutoTranslate.key`.
    public var autoTranslate: [String: ChatAutoTranslate] = [:]
    /// The chats whose messages sent from this Mac are taken back on their own, by `ChatAutoRetract.key`.
    public var autoRetract: Set<String> = []
    /// The privacy mode (hiding chats on screen); the views read what it hides from `\.chatPrivacyHidden`.
    public var privacy = ChatPrivacy()

    public init() {}
    public init(_ s: AppSettings) {
        appearance = s.chatAppearance; primaryBubbles = s.chatPrimaryBubbles; wallpaper = s.chatWallpaper
        wallpaperDim = s.chatWallpaperDim; sendMarkdown = s.chatSendMarkdown; notifications = s.chatNotifications
        notifyWhileViewing = s.chatNotifyWhileViewing; sendTypingStatus = s.chatSendTypingStatus; reactions = s.chatReactions
        cacheLimitMb = s.chatCacheLimitMb; autoDownloadVideos = s.chatAutoDownloadVideos
        autoDownloadVideoMb = s.chatAutoDownloadVideoMb; textScale = s.chatTextScale
        stickerSuggestions = s.chatStickerSuggestions
        replyRole = ChatReplyRole(rawValue: s.chatAiReplyRole) ?? .auto
        translationLang = s.translationLang; translationModel = s.translationModel; privacy = s.chatPrivacy
        autoTranslate = s.chatAutoTranslate; autoRetract = s.chatAutoRetract
    }

    /// Whether what the user sends to `chat` from this Mac is taken back on its own.
    public func autoRetract(_ chat: ChatConversation) -> Bool {
        !autoRetract.isEmpty && autoRetract.contains(ChatAutoRetract.key(accountId: chat.accountId, chatGid: chat.gid))
    }

    /// What `chat` translates on its own; nil: nothing.
    public func autoTranslate(_ chat: ChatConversation) -> ChatAutoTranslate? {
        autoTranslate.isEmpty ? nil : autoTranslate[ChatAutoTranslate.key(accountId: chat.accountId, chatGid: chat.gid)]
    }
}

private struct ChatSettingsKey: EnvironmentKey { static let defaultValue = ChatSettings() }
public extension EnvironmentValues {
    var chatSettings: ChatSettings {
        get { self[ChatSettingsKey.self] }
        set { self[ChatSettingsKey.self] = newValue }
    }
}

public extension View {
    func chatSettings(_ settings: ChatSettings) -> some View { environment(\.chatSettings, settings) }
}

import CoreDomain
import Foundation

/// What a linked piece of work is, as far as its address tells, in the order the chat's Work tab offers them.
/// Ported from: lib/features/chat/domain/usecases/list_chat_work.dart
public enum ChatWorkKind: CaseIterable, Hashable, Sendable { case task, bug, mergeRequest }

/// A task, bug or merge request a chat mentions: its address, what it is, and the newest message naming it.
public struct ChatWorkLink: Hashable, Sendable, Identifiable {
    public var url: String
    public var kind: ChatWorkKind
    public var messageServerId: Int?
    public var at: Date
    public var id: String { url }

    public init(url: String, kind: ChatWorkKind, messageServerId: Int?, at: Date) {
        self.url = url; self.kind = kind; self.messageServerId = messageServerId; self.at = at
    }
}

/// The ZenTao tasks and bugs and the merge requests a chat's messages link, the one mentioned last first, each once
/// however often it was linked. Stories and issues are left out: they have no flow to follow here.
/// Ported from: lib/features/chat/domain/usecases/list_chat_work.dart
public struct ListChatWork: Sendable {
    public init() {}

    /// `messages` newest first; `urls` gives the addresses a message holds.
    public func callAsFunction(_ messages: [ChatMessage], urls: (ChatMessage) -> [String]) -> [ChatWorkLink] {
        var seen = Set<String>()
        var found: [ChatWorkLink] = []
        for message in messages where !message.deleted {
            for url in urls(message) {
                guard let (key, kind) = Self.identify(url), seen.insert(key).inserted else { continue }
                found.append(ChatWorkLink(url: url, kind: kind, messageServerId: message.serverId, at: message.sentAt))
            }
        }
        return found
    }

    /// What `url` names, the same however it is written (a query or a path, upper or lower case), and its kind.
    static func identify(_ url: String) -> (key: String, kind: ChatWorkKind)? {
        if let ticket = FindLinkedTicket.parse(url) {
            let kind: ChatWorkKind
            switch ticket.type {
            case "bug": kind = .bug
            case "task": kind = .task
            default: return nil
            }
            return ("zentao \(ticket.type) \(ticket.id) \(ticket.host.lowercased())", kind)
        }
        if let mr = ParseMergeRequestLink()(url), mr.kind == .mergeRequest {
            return ("\(mr.provider.rawValue) \(mr.host) \(mr.project.lowercased()) \(mr.number)", .mergeRequest)
        }
        return nil
    }
}

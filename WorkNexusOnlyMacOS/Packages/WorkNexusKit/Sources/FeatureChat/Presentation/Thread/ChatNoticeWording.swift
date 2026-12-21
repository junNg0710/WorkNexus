/// Not in the Flutter app.
import CoreUI
import Foundation

/// The server writes its notices in its own language, Chinese on most ZenTao servers: a group's ("@A 邀请 @B 加入了讨论组。")
/// and the titles of ZenTao's notifications ("Thanh 指派了2个Bug"). These are said again in the app's language; a text that
/// reads like none of them is shown as it came.
enum ChatNoticeWording {
    /// What a group notice says.
    enum Group: Equatable {
        case invited(by: String, members: [String])
        case left(String)
        case dismissed(String)
        case created(by: String, name: String)
        case renamed(by: String, name: String)
    }

    /// What a ZenTao notification's title says: someone did something to some bugs, tasks or stories.
    struct Title: Equatable {
        enum Kind: String { case bug, task, story }
        var name: String
        /// The verb, as `verbs` names it.
        var verb: String
        var count: Int
        var kind: Kind
    }

    private static let invited = RX(#"^(.+?) 邀请 (.+) 加入了讨论组。?$"#)
    private static let left = RX(#"^(.+?) 退出了当前讨论组。?$"#)
    private static let dismissed = RX(#"^(.+?) 解散了当前讨论组。?$"#)
    private static let created = RX(#"^(.+?) 创建了讨论组 (.+?)。?$"#)
    private static let renamed = RX(#"^(.+?) 将讨论组名称更改为 (.+?)。?$"#)
    private static let title = RX(#"^(.+?) ?(指派了|创建了|编辑了|激活了|解决了|关闭了|确认了|评论了|完成了|启动了|暂停了|取消了|删除了)(\d+)个(Bug|任务|需求)$"#)
    /// The verbs of a title, by the server's word.
    static let verbs: [String: String] = [
        "指派了": "assigned", "创建了": "created", "编辑了": "edited", "激活了": "activated", "解决了": "resolved",
        "关闭了": "closed", "确认了": "confirmed", "评论了": "commented", "完成了": "finished", "启动了": "started",
        "暂停了": "paused", "取消了": "canceled", "删除了": "deleted",
    ]
    /// Who ZenTao's notifications come from, as the server names it.
    static let zentaoSender = "禅道项目管理"

    static func parseGroup(_ text: String) -> Group? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let m = invited.first(t), let a = m[1], let b = m[2] {
            return .invited(by: a, members: b.components(separatedBy: "、").map { $0.trimmingCharacters(in: .whitespaces) })
        }
        if let m = left.first(t), let a = m[1] { return .left(a) }
        if let m = dismissed.first(t), let a = m[1] { return .dismissed(a) }
        if let m = renamed.first(t), let a = m[1], let n = m[2] { return .renamed(by: a, name: n) }
        if let m = created.first(t), let a = m[1], let n = m[2] { return .created(by: a, name: n) }
        return nil
    }

    static func parseTitle(_ text: String) -> Title? {
        guard let m = title.first(text.trimmingCharacters(in: .whitespaces)), let name = m[1], let word = m[2], let verb = verbs[word],
              let count = m[3].flatMap({ Int($0) }), let k = m[4] else { return nil }
        let kind: Title.Kind = k == "任务" ? .task : k == "需求" ? .story : .bug
        return Title(name: name.trimmingCharacters(in: .whitespaces), verb: verb, count: count, kind: kind)
    }

    /// A group notice in the app's language, its mentions kept; any other text as it is.
    static func group(_ text: String) -> String {
        switch parseGroup(text) {
        case .invited(let a, let members)?:
            let list = members.joined(separator: shellString("chatNoticeListSeparator", ", "))
            return shellString("chatNoticeInvited", "{actor} added {members} to the group", ["actor": a, "members": list])
        case .left(let a)?: return shellString("chatNoticeLeft", "{actor} left the group", ["actor": a])
        case .dismissed(let a)?: return shellString("chatNoticeDismissed", "{actor} dismissed the group", ["actor": a])
        case .created(let a, let n)?: return shellString("chatNoticeCreated", "{actor} created the group {name}", ["actor": a, "name": n])
        case .renamed(let a, let n)?: return shellString("chatNoticeRenamed", "{actor} renamed the group to {name}", ["actor": a, "name": n])
        case nil: return text
        }
    }

    /// A ZenTao notification's title in the app's language; any other title as it is.
    static func title(_ text: String) -> String {
        guard let t = parseTitle(text) else { return text }
        let key = "zentaoNoticeVerb" + t.verb.prefix(1).uppercased() + t.verb.dropFirst()
        let verb = appString(key, t.verb)
        let items: String = switch (t.kind, t.count == 1) {
        case (.bug, true): appString("zentaoNoticeBug", "bug")
        case (.bug, false): appString("zentaoNoticeBugs", "bugs")
        case (.task, true): appString("zentaoNoticeTask", "task")
        case (.task, false): appString("zentaoNoticeTasks", "tasks")
        case (.story, true): appString("zentaoNoticeStory", "story")
        case (.story, false): appString("zentaoNoticeStories", "stories")
        }
        return shellString("zentaoNoticeTitle", "{name} {verb} {count} {items}", ["name": t.name, "verb": verb, "count": "\(t.count)", "items": items])
    }

    /// Who a notification is from, ZenTao's own name said in the app's language.
    static func sender(_ name: String) -> String { name == zentaoSender ? appString("zentaoNoticeSender", "ZenTao") : name }
}

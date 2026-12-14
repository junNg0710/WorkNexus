/// Not in the Flutter app.
import CoreDomain
import CoreUI
import SwiftUI

/// The one search of the app (⌘K, `SpotlightSearch`): the workspace's bugs and tasks stored on this Mac, and the chat's own
/// search (chats, people, messages) when there is a chat account. "All" lists a few of each; a tab narrows it to bugs,
/// tasks, or one kind of chat message.
///
/// This Mac stores a part of the tickets a server has (those assigned to the account, the lists that were opened), so
/// once the stored ones are listed the servers are asked for the same search (`reach`) and what they find is listed too.
@MainActor
enum WorkspaceSearch {
    static let all = "all", bugs = "bugs", tasks = "tasks"
    /// How many of each kind "All" lists before its "Show all" row.
    private static let few = 4
    /// How many a bugs or tasks tab lists (every match would be thousands of rows).
    private static let most = 200

    static func make(model: ShellModel, chat: PlaceSearch?) -> PlaceSearch {
        // The chat's tabs after the tickets', its own "all" being this one.
        let chatScopes = (chat?.scopes ?? []).filter { $0.id != all }
        return PlaceSearch(
            placeholder: appString("spotlightPlaceholder", "Search bugs, tasks, chats and messages…"),
            scopes: [PlaceSearchScope(id: all, title: appString("chatSearchKindAll", "All")),
                     PlaceSearchScope(id: bugs, title: appString("bugs", "Bugs")),
                     PlaceSearchScope(id: tasks, title: appString("tasks", "Tasks"))] + chatScopes,
            options: chat?.options ?? [],
            note: appString("spotlightNote", "Searches the bugs, tasks and chats stored on this Mac, then asks the server for bugs and tasks that are not. In chats, narrow it with from:name, in:chat, has:file or \"exact words\"."),
            suggestions: { await chat?.suggestions() ?? [] },
            remember: { chat?.remember($0) },
            reach: { request in
                let scope = request.scope ?? all
                guard scope == all || scope == bugs || scope == tasks else { return .nothing }
                return await model.serverFinds.reach(accounts: model.workspaceAccounts, query: request.query,
                                                     kinds: scope == bugs ? ["bug"] : scope == tasks ? ["task"] : [],
                                                     limit: scope == all ? SearchServerTickets.few : SearchServerTickets.most)
            },
            search: { request in
                let scope = request.scope ?? all
                guard scope == all || scope == bugs || scope == tasks else { return await chat?.search(request) ?? [] }
                let found = await tickets(model, request.query)
                let marks = request.query.split(whereSeparator: \.isWhitespace).map { String($0.hasPrefix("#") ? $0.dropFirst() : $0) }
                if scope == bugs { return section(found.bugs, bugs, marks, model, cap: most) }
                if scope == tasks { return section(found.tasks, tasks, marks, model, cap: most) }
                let ticketHits = section(found.bugs, bugs, marks, model, cap: few) + section(found.tasks, tasks, marks, model, cap: few)
                    + section(found.others, "others", marks, model, cap: few)
                let chatHits = await chat?.search(request) ?? []
                // An id typed is a ticket looked for. Words: the chats and people found, the tickets, then the messages
                // (a long list, which would push the tickets out of sight).
                if SearchTicketsByKind.looksLikeKey(request.query) { return ticketHits + chatHits }
                return chatHits.filter { !$0.later } + ticketHits + chatHits.filter(\.later)
            })
    }

    /// The workspace's tickets matching `query`, worked out off the main thread (there can be tens of thousands): those
    /// stored, and those a server found for it a moment ago - which are stored too, but may not have been read back yet.
    private static func tickets(_ model: ShellModel, _ query: String) async -> TicketMatches {
        let mine = Set(model.workspaceAccounts.map(\.id))
        let found = model.serverFinds.found(query).filter { mine.contains($0.accountId) }
        let known = model.detail.tickets
        let stored = known.values.filter { mine.contains($0.accountId) } + found.filter { known[$0.id] == nil }
        let named = found.map(\.id)
        return await Task.detached(priority: .userInitiated) { SearchTicketsByKind()(tickets: stored, query: query, found: named) }.value
    }

    /// The tickets of one kind under its heading; past `cap`, a row that lists them all (in "All": the kind's own tab).
    private static func section(_ list: [Ticket], _ kind: String, _ marks: [String], _ model: ShellModel, cap: Int) -> [PlaceSearchHit] {
        let title = kind == bugs ? appString("bugs", "Bugs") : kind == tasks ? appString("tasks", "Tasks") : appString("spotlightOtherTickets", "Other tickets")
        var hits = list.prefix(cap).map { row($0, section: title, marks, model) }
        if list.count > cap, cap == few, kind != "others" {
            let label = kind == bugs ? appString("spotlightAllBugs", "Show all {count} bugs") : appString("spotlightAllTasks", "Show all {count} tasks")
            hits.append(PlaceSearchHit(id: "all.\(kind)", section: title, icon: "",
                                       title: label.replacingOccurrences(of: "{count}", with: "\(list.count)"), action: .narrow(kind)))
        }
        return hits
    }

    private static func row(_ t: Ticket, section: String, _ marks: [String], _ model: ShellModel) -> PlaceSearchHit {
        let icon = switch t.externalType?.lowercased() { case "bug": "ladybug"; case "task": "checklist"; default: "doc.text" }
        let who = t.assignee.map { " · \($0)" } ?? ""
        let key = t.externalKey.hasPrefix("#") ? t.externalKey : "#\(t.externalKey)"
        return PlaceSearchHit(id: "ticket:\(t.id)", section: section, icon: icon, title: t.title, subtitle: "\(key)\(who)",
                              detail: statusLabel(t.status), marks: marks, marksTitle: true, action: .open { open(t, model) })
    }

    /// Goes to the ticket's account (so the panel sits over its own place) and opens it.
    private static func open(_ t: Ticket, _ model: ShellModel) {
        if model.nav.rail != .account(t.accountId) { model.nav.select(.account(t.accountId)) }
        model.nav.openTicket(t.id)
    }
}

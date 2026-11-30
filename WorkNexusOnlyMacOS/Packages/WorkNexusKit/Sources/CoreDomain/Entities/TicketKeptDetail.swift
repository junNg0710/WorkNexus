import Foundation

/// Not in the Flutter app (there a list's write replaces the row, and a parent task's subtasks are gone from its page
/// until the task is opened again).
extension Ticket {
    /// This ticket as a list gave it, with what only its own page tells kept from `stored`, the row that page wrote.
    /// A list names none of a parent task's subtasks, or only some, and gives people and places by login and id alone;
    /// written as it is, it would empty the task's page while it is being read. What the list does tell stays the
    /// newer word, on the subtasks it names too.
    public func keepingDetail(of stored: Ticket?) -> Ticket {
        guard case .zentaoTask(var listed)? = providerEntity, case .zentaoTask(let kept)? = stored?.providerEntity else { return self }
        listed.subtasks = TicketSubtask.keeping(kept.subtasks, listed: listed.subtasks)
        listed.isParent = listed.isParent || !listed.subtasks.isEmpty
        if listed.parentName == nil, listed.parentId == kept.parentId { listed.parentName = kept.parentName }
        if listed.executionName == nil, listed.execution == kept.execution { listed.executionName = kept.executionName }
        if listed.storyTitle == nil, listed.story == kept.story { listed.storyTitle = kept.storyTitle }
        // A list gives a person as their login; their page gives their name.
        if listed.openedByHandle == kept.openedByHandle, listed.openedBy == nil || listed.openedBy == listed.openedByHandle {
            listed.openedBy = kept.openedBy ?? listed.openedBy
        }
        if listed.finishedByHandle == kept.finishedByHandle, listed.finishedBy == nil || listed.finishedBy == listed.finishedByHandle {
            listed.finishedBy = kept.finishedBy ?? listed.finishedBy
        }
        var out = self
        out.providerEntity = .zentaoTask(listed)
        return out
    }
}

extension TicketSubtask {
    /// `kept`, the subtasks a task's own page listed, brought up to date by the ones a list names: a subtask both
    /// know takes the list's title, status and priority (who holds it and its place in the family stay the page's: a
    /// list gives a login where the page gave a name), and one only the list knows is added. None is dropped: a list
    /// leaves subtasks out, so only the task's own page says one is gone.
    public static func keeping(_ kept: [TicketSubtask], listed: [TicketSubtask]) -> [TicketSubtask] {
        guard !kept.isEmpty else { return listed }
        let fresh = Dictionary(listed.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let known = Set(kept.map(\.id))
        let updated = kept.map { old -> TicketSubtask in
            guard let now = fresh[old.id] else { return old }
            var s = old
            s.title = now.title; s.status = now.status; s.priority = now.priority ?? old.priority
            return s
        }
        return updated + listed.filter { !known.contains($0.id) }
    }
}

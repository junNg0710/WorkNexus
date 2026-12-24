/// Not in the Flutter app.
import CoreDomain
import Foundation

/// Takes back the messages sent from this Mac to the chats set to (`ChatAutoRetract`), `delay` after each was delivered.
/// A message whose turn comes while it cannot be taken back (chat is offline) is tried again every `retryEvery` until
/// `lastTry`: after that the server no longer takes it back, so it is given up and told through `failures`.
///
/// The wait is on the continuous clock: it runs on while the Mac sleeps, so a message whose turn passed in its sleep is
/// taken back as it wakes instead of the sleep's length later, past the server's two minutes.
final class ChatAutoRetractor: @unchecked Sendable {
    /// Takes one message back; `.success` also when nothing is left to take back (taken back by hand, gone).
    typealias Retract = @Sendable (_ accountId: String, _ messageGid: String) async -> Outcome<Void>

    private struct Waiting {
        var accountId: String
        var chatGid: String
        var since: ContinuousClock.Instant
        var task: Task<Void, Never>
    }

    private let retract: Retract
    private let delay: TimeInterval
    private let lastTry: TimeInterval
    private let retryEvery: TimeInterval
    private let chats = Locked<Set<String>>([])
    private let waiting = Locked<[String: Waiting]>([:])
    private let failed = Broadcast<ChatAutoRetractFailure>()

    init(delay: TimeInterval = ChatAutoRetract.delay, lastTry: TimeInterval = ChatAutoRetract.lastTry,
         retryEvery: TimeInterval = ChatAutoRetract.retryEvery, retract: @escaping Retract) {
        self.delay = delay; self.lastTry = lastTry; self.retryEvery = retryEvery; self.retract = retract
    }

    var failures: AsyncStream<ChatAutoRetractFailure> { failed.stream() }
    /// How many messages wait for their turn.
    var waitingCount: Int { waiting.current.count }

    /// The chats whose messages are taken back. What still waits in a chat left out stays in the chat.
    func setChats(_ keys: Set<String>) {
        chats.with { $0 = keys }
        let dropped = waiting.with { all -> [Task<Void, Never>] in
            let gone = all.filter { !keys.contains(ChatAutoRetract.key(accountId: $0.value.accountId, chatGid: $0.value.chatGid)) }
            gone.keys.forEach { all[$0] = nil }
            return gone.values.map(\.task)
        }
        dropped.forEach { $0.cancel() }
    }

    /// A message was delivered: in a chat set to, its turn comes `delay` from now.
    func delivered(accountId: String, chatGid: String, messageGid gid: String) {
        guard chats.current.contains(ChatAutoRetract.key(accountId: accountId, chatGid: chatGid)) else { return }
        let since = ContinuousClock.now, wait = delay
        let previous = waiting.with { all -> Task<Void, Never>? in
            let old = all[gid]?.task
            let task = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(wait), clock: .continuous) } catch { return }
                await self?.takeBack(accountId, chatGid, gid, since: since)
            }
            all[gid] = Waiting(accountId: accountId, chatGid: chatGid, since: since, task: task)
            return old
        }
        previous?.cancel()
    }

    /// Takes back now everything that waits, without waiting for its turn; returns once each was taken back or given up.
    func flush() async {
        let tasks = waiting.with { all -> [Task<Void, Never>] in
            Array(all.keys).map { gid in
                let entry = all[gid]!
                entry.task.cancel()
                let task = Task { [weak self] in
                    await self?.takeBack(entry.accountId, entry.chatGid, gid, since: entry.since) ?? ()
                }
                all[gid]?.task = task
                return task
            }
        }
        for task in tasks { await task.value }
    }

    private func takeBack(_ accountId: String, _ chatGid: String, _ gid: String, since: ContinuousClock.Instant) async {
        while !Task.isCancelled {
            let result = await retract(accountId, gid)
            // Turned off, or hurried by `flush`, while the request ran: whoever did that owns the message now.
            if Task.isCancelled { return }
            guard case .failure(let failure) = result else { break }
            let left = lastTry - Self.seconds(ContinuousClock.now - since)
            if left <= 0 {
                Diagnostics.warning("chat", "A message could not be taken back on its own in time: \(failure.message)")
                failed.send(ChatAutoRetractFailure(accountId: accountId, chatGid: chatGid, messageGid: gid, reason: failure.message))
                break
            }
            do { try await Task.sleep(for: .seconds(min(retryEvery, left)), clock: .continuous) } catch { return }
        }
        if !Task.isCancelled { waiting.with { $0[gid] = nil } }
    }

    private static func seconds(_ d: Duration) -> TimeInterval {
        TimeInterval(d.components.seconds) + TimeInterval(d.components.attoseconds) / 1e18
    }
}

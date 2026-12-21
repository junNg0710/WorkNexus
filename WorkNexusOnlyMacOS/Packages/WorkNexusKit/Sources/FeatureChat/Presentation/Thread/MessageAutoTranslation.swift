/// Not in the Flutter app.
import CoreDomain
import Foundation

/// Translates what a chat shows, on its own, when the chat is set to (`ChatAutoTranslate`): the messages on screen, a
/// moment after they came into view, a few at a time and the newest first. A message is looked at once: one translated
/// before shows from storage, one whose translation the user hid stays hidden, one already in the chat's language is
/// left alone (`ShouldAutoTranslate`).
///
/// It never tells the user anything: with no translator set up it does nothing, and when translating keeps failing it
/// stops for a while instead of putting an error under every message.
@MainActor
final class MessageAutoTranslation {
    private let controller: MessageTranslationController
    private let wants: ShouldAutoTranslate
    /// The messages of the rows with these ids, oldest first (the timeline's rows).
    private let messages: (Set<String>) -> [ChatMessage]
    private let now: () -> Date
    private(set) var rule: ChatAutoTranslate?
    private var model = ""
    private var visible: Set<String> = []
    private var seen: Set<String> = []
    private var queue: [ChatMessage] = []
    private var running = 0
    private var settling: Task<Void, Never>?
    private var failures = 0
    private var restingUntil: Date?
    private var readyUntil: Date?

    /// How many messages are translated at a time.
    static let parallel = 2
    /// How long a message must stay on screen before it is translated: none is, in a list being scrolled through.
    static let settle = Duration.milliseconds(400)
    /// After this many failures in a row nothing more is tried for `rest` seconds.
    static let failuresBeforeRest = 3
    static let rest: TimeInterval = 120
    /// How long a "the translator is set up" answer is trusted (asking can start a command-line tool).
    static let readyFor: TimeInterval = 60

    init(controller: MessageTranslationController, language: @escaping @Sendable (String) -> String? = TextLanguage.guess,
         now: @escaping () -> Date = { Date() }, messages: @escaping (Set<String>) -> [ChatMessage]) {
        self.controller = controller; wants = ShouldAutoTranslate(language: language); self.now = now; self.messages = messages
    }

    /// The chat's rule (nil: it translates nothing on its own) and the model to translate with. Another language starts
    /// over: what is on screen is translated into it.
    func set(rule: ChatAutoTranslate?, model: String) {
        self.model = model
        guard rule != self.rule else { return }
        let restart = rule?.lang != self.rule?.lang || rule?.own != self.rule?.own || rule?.old != self.rule?.old
        self.rule = rule
        controller.chatLang = rule?.lang
        if restart { seen = []; queue = []; failures = 0; restingUntil = nil }
        if rule != nil { settle() }
    }

    /// The rows on screen changed.
    func showing(_ ids: Set<String>) {
        visible = ids
        if rule != nil { settle() }
    }

    private func settle() {
        settling?.cancel()
        settling = Task { [weak self] in
            try? await Task.sleep(for: Self.settle)
            guard !Task.isCancelled else { return }
            await self?.take()
        }
    }

    /// Queues the messages on screen that the rule covers and were not looked at yet, the newest first.
    func take() async {
        guard let rule, controller.available, !resting else { return }
        let fresh = messages(visible).reversed().filter { !seen.contains($0.gid) }
        guard !fresh.isEmpty else { return }
        for m in fresh {
            seen.insert(m.gid)
            if controller.language(of: m.gid) != rule.lang, wants(m, rule: rule) { queue.append(m) }
        }
        pump()
    }

    private var resting: Bool { restingUntil.map { now() < $0 } ?? false }

    private func pump() {
        while running < Self.parallel, !queue.isEmpty, let rule {
            let m = queue.removeFirst()
            // Scrolled away while it waited: looked at again when it is back.
            guard visible.contains(m.gid) else { seen.remove(m.gid); continue }
            running += 1
            Task { [weak self] in
                guard let self else { return }
                let outcome = await controller.translateOnItsOwn(m, lang: rule.lang, model: model) { [weak self] in
                    await self?.ready() ?? false
                }
                running -= 1
                finished(m, outcome)
            }
        }
    }

    /// Whether translating can run, asked quietly and not more often than every `readyFor` seconds.
    private func ready() async -> Bool {
        if let readyUntil, now() < readyUntil { return true }
        guard let check = controller.services.translatorReady else { return true }
        guard await check() else { return false }
        readyUntil = now().addingTimeInterval(Self.readyFor)
        return true
    }

    private func finished(_ m: ChatMessage, _ outcome: MessageTranslationController.OwnOutcome) {
        switch outcome {
        case .shown, .hidden: failures = 0
        case .failed: failures += 1
        case .notReady: failures = Self.failuresBeforeRest
        }
        if outcome == .failed || outcome == .notReady {
            // Tried again when it is next on screen after the rest.
            seen.remove(m.gid)
            if failures >= Self.failuresBeforeRest {
                restingUntil = now().addingTimeInterval(Self.rest)
                for waiting in queue { seen.remove(waiting.gid) }
                queue = []; failures = 0
                return
            }
        }
        pump()
    }
}

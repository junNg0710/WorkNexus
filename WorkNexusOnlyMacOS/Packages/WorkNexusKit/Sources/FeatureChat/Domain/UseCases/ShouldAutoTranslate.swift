/// Not in the Flutter app.
import CoreDomain
import Foundation

/// Whether a chat set to translate what it shows (`ChatAutoTranslate`) translates `message` on its own: a text someone
/// else wrote - the user's own too when the rule says so - sent since the rule was turned on (earlier ones too when it
/// says so), that has words to read and is not in the chat's language already. Mentions, links and code are not words. A text whose language cannot be told is translated.
public struct ShouldAutoTranslate: Sendable {
    /// The language a text is written in (a BCP-47 code: "vi", "zh-Hans"); nil when it cannot be told.
    private let language: @Sendable (String) -> String?
    private static let noise = RX(#"\[@[^\]]+\]\(@#\d+\)|```[\s\S]*?```|`[^`\n]*`|https?://\S+|@[\w.\-]+"#)
    /// Fewer letters than this say nothing worth a translation ("ok", "hi", "12:30"); two are enough where a letter is
    /// a word or a syllable (Chinese, Japanese, Korean).
    static let minLetters = 4, minWideLetters = 2

    public init(language: @escaping @Sendable (String) -> String?) { self.language = language }

    public func callAsFunction(_ message: ChatMessage, rule: ChatAutoTranslate) -> Bool {
        guard !message.deleted, !message.isNotice, rule.own || !message.isMine, case .text(let text, _) = message.content else { return false }
        if !rule.old, let since = rule.since, message.sentAt < since { return false }
        let words = Self.words(text)
        guard Self.hasEnoughLetters(words) else { return false }
        guard let written = language(words) else { return true }
        return !Self.same(written, rule.lang)
    }

    /// The words of a message's text: what is left without its mentions, links and code.
    static func words(_ text: String) -> String { noise.replace(text) { _ in " " }.trimmingCharacters(in: .whitespacesAndNewlines) }

    static func hasEnoughLetters(_ words: String) -> Bool {
        var letters = 0
        for scalar in words.unicodeScalars where scalar.properties.isAlphabetic {
            letters += 1
            // From the CJK blocks on (U+2E80): Han, kana, Hangul.
            if letters >= (scalar.value >= 0x2E80 ? minWideLetters : minLetters) { return true }
        }
        return false
    }

    /// Whether a translation says nothing the text did not: the text was in that language already, so there is nothing to
    /// show under it. Letters and digits are compared, whatever their case, spacing and punctuation.
    public static func adds(_ translation: String, to text: String) -> Bool {
        func bare(_ s: String) -> String { String(String.UnicodeScalarView(words(s).lowercased().unicodeScalars.filter { $0.properties.isAlphabetic || $0.properties.numericType != nil })) }
        return bare(translation) != bare(text)
    }

    /// Whether two language codes name one language ("zh-Hans" and "zh", "en-US" and "en").
    public static func same(_ a: String, _ b: String) -> Bool { primary(a) == primary(b) }
    private static func primary(_ code: String) -> String {
        String(code.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" }).first ?? "")
    }
}

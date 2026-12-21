/// Not in the Flutter app.
import NaturalLanguage

/// The language a text is written in, as macOS reads it.
enum TextLanguage {
    /// How sure the guess must be to count: a short line in one language often reads as another.
    static let sure = 0.6

    /// A BCP-47 code ("vi", "en", "zh-Hans"); nil when the text is too short or too mixed to tell.
    static func guess(_ text: String) -> String? {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        guard let best = recognizer.languageHypotheses(withMaximum: 1).first, best.value >= sure else { return nil }
        return best.key.rawValue
    }
}

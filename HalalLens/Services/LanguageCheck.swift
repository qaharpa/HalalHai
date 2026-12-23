import Foundation
import NaturalLanguage

enum LanguageCheck {
    /// Languages the ingredient rules have words for.
    private static let covered: Set<NLLanguage> = [.english, .arabic, .urdu, .french, .german, .spanish, .italian, .dutch, .turkish, .indonesian, .malay]

    /// False only when the text is clearly in some other language.
    static func isSupported(_ text: String?) -> Bool {
        guard let text, text.filter(\.isLetter).count >= 20 else { return true }
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        guard let best = recognizer.languageHypotheses(withMaximum: 1).first else { return true }
        return covered.contains(best.key) || best.value < 0.7
    }
}

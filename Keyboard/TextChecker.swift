import UIKit

final class TextChecker: SpellChecking {
    private let checker = UITextChecker()
    private let language: String = {
        let languages = UITextChecker.availableLanguages
        return languages.first { $0 == "en_US" } ?? languages.first { $0.hasPrefix("en") } ?? "en"
    }()

    func isMisspelled(_ word: String) -> Bool {
        checker.rangeOfMisspelledWord(in: word, range: range(of: word), startingAt: 0, wrap: false, language: language)
            .location != NSNotFound
    }

    func guesses(for word: String) -> [String] {
        checker.guesses(forWordRange: range(of: word), in: word, language: language) ?? []
    }

    func completions(for word: String) -> [String] {
        checker.completions(forPartialWordRange: range(of: word), in: word, language: language) ?? []
    }

    /// Only called when you tap your own typed word, so the dictionary learns words on purpose.
    func learn(_ word: String) {
        UITextChecker.learnWord(word)
    }

    private func range(of word: String) -> NSRange {
        NSRange(location: 0, length: (word as NSString).length)
    }
}

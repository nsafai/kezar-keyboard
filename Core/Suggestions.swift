import Foundation

protocol SpellChecking {
    func isMisspelled(_ word: String) -> Bool
    func guesses(for word: String) -> [String]
    func completions(for word: String) -> [String]
}

/// A Text Replacement or contact name from iOS. For contacts `input` equals `output`.
struct LexiconEntry: Equatable {
    let input: String
    let output: String
}

/// What the suggestion bar shows. The bar never changes text unless it is tapped.
enum BarContent: Equatable {
    case empty
    case title(String)
    case emoji([String])
    case colon([String])
    case typing(word: String, misspelled: Bool, candidates: [String])
    case undo(original: String)
}

struct SuggestionEngine {
    var checker: SpellChecking
    var lexicon: [LexiconEntry] = []

    /// Suggestions for the word being typed. Nothing here is ever applied without a tap.
    func typing(_ word: String, spellCheck: Bool) -> BarContent {
        let misspelled = spellCheck && word.count > 1 && checker.isMisspelled(word)
        var candidates: [String] = []
        if let fix = AutoFix.fix(word) { candidates.append(fix) }
        let lower = word.lowercased()
        for entry in lexicon where entry.input.lowercased() == lower && entry.output != word {
            candidates.append(entry.output)
        }
        if word.count >= 2 {
            for entry in lexicon where entry.input == entry.output
                && entry.input.lowercased().hasPrefix(lower) && entry.output.count > word.count {
                candidates.append(entry.output)
            }
        }
        if misspelled {
            candidates += checker.guesses(for: word).map { TextContext.matchCase(of: word, to: $0) }
        } else if word.count >= 2 {
            candidates += checker.completions(for: word).map { TextContext.matchCase(of: word, to: $0) }
        }
        var seen: Set<String> = [word]
        let unique = candidates.filter { seen.insert($0).inserted }
        return .typing(word: word, misspelled: misspelled, candidates: Array(unique.prefix(2)))
    }

    /// The change a space (or punctuation) makes on its own: formatting fixes, and the user's
    /// own Text Replacements. Contact names that differ only in case are suggested, not applied,
    /// so "will" never turns into "Will".
    func replacementOnCommit(_ word: String) -> String? {
        if let fix = AutoFix.fix(word) { return fix }
        let lower = word.lowercased()
        return lexicon.first {
            $0.input.lowercased() == lower && $0.output.lowercased() != lower
        }?.output
    }
}

import Foundation

enum TextContext {
    static func isWordCharacter(_ c: Character) -> Bool {
        c.isLetter || c == "'" || c == "\u{2019}"
    }

    static func isShortcodeCharacter(_ c: Character) -> Bool {
        (c.isASCII && (c.isLetter || c.isNumber)) || c == "_" || c == "+" || c == "-"
    }

    /// The word being typed: the run of letters and apostrophes right before the cursor.
    static func currentWord(_ before: String) -> String {
        String(before.reversed().prefix(while: isWordCharacter).reversed())
    }

    /// Only auto-edit standalone words. Suggestions can still use a token's final letters.
    static func standaloneWord(_ before: String) -> String {
        let word = currentWord(before)
        let prefix = before.dropLast(word.count)
        let boundary = prefix.reversed().drop(while: { "([{“\"«".contains($0) }).first
        return boundary?.isWhitespace == false ? "" : word
    }

    /// The query after a `:` that starts a word, once it has two or more characters.
    /// "see you :tac" gives "tac"; "7:30", "Note:" and "re:thing" give nil.
    static func colonQuery(_ before: String) -> String? {
        let tail = before.reversed().prefix(while: isShortcodeCharacter)
        guard tail.count >= 2 else { return nil }
        let colonIndex = before.index(before.endIndex, offsetBy: -tail.count - 1, limitedBy: before.startIndex)
        guard let colonIndex, before[colonIndex] == ":" else { return nil }
        if colonIndex > before.startIndex {
            guard before[before.index(before: colonIndex)].isWhitespace else { return nil }
        }
        let query = String(tail.reversed()).lowercased()
        // Signed thumbs shortcodes are valid, but ordinary numeric queries are not.
        guard query == "+1" || query == "-1" || query.contains(where: { $0.isLetter }) else { return nil }
        return query
    }

    /// Whether the next letter should be a capital, for sentence-style auto-capitalization.
    static func startsSentence(_ before: String) -> Bool {
        if before.isEmpty { return true }
        guard let last = before.last, last.isWhitespace else { return false }
        if last.isNewline { return true }
        let trimmed = before.reversed().drop(while: { $0 == " " })
        guard let previous = trimmed.first else { return true }
        return previous.isNewline || ".!?".contains(previous)
    }

    /// Whether a second space should turn "word " into "word. ".
    static func allowsDoubleSpacePeriod(_ before: String) -> Bool {
        guard before.hasSuffix(" "), !before.hasSuffix("  ") else { return false }
        let previous = before.dropLast().last
        return previous.map { $0.isLetter || $0.isNumber } ?? false
    }

    static func matchCase(of typed: String, to candidate: String) -> String {
        guard let first = typed.first, first.isUppercase else { return candidate }
        if typed.count > 1, typed == typed.uppercased() { return candidate.uppercased() }
        return candidate.prefix(1).uppercased() + candidate.dropFirst()
    }
}

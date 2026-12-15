import Foundation

/// One edit at the cursor. Counts use Swift Characters, including multi-scalar emoji.
struct TypingEdit: Equatable {
    let deleteCount: Int
    let insert: String
}

/// Short-lived state for edits that depend on the previous key.
struct TypingEngine {
    private struct Fix {
        let original: String
        let trailing: String
        let inserted: String
    }

    private var pending: Fix?
    private var rejected: String?
    private var lastSpace: TimeInterval?
    private static let doubleSpaceInterval: TimeInterval = 0.5

    mutating func reset() {
        self = TypingEngine()
    }

    mutating func interruptSpace() {
        lastSpace = nil
    }

    mutating func commit(before: String, trailing: String, at time: TimeInterval,
                         replacement: (String) -> String?) -> TypingEdit {
        let previous = lastSpace
        let skip = rejected
        reset()
        if trailing == " " {
            if let previous, (0...Self.doubleSpaceInterval).contains(time - previous),
               TextContext.allowsDoubleSpacePeriod(before) {
                return TypingEdit(deleteCount: 1, insert: ". ")
            }
            lastSpace = time
        }
        let word = TextContext.standaloneWord(before)
        guard !word.isEmpty, word != skip, let value = replacement(word) else {
            return TypingEdit(deleteCount: 0, insert: trailing)
        }
        return replace(original: word, trailing: trailing, with: value + trailing)
    }

    mutating func convertShortcode(original: String, emoji: String) -> TypingEdit {
        reset()
        return replace(original: original, trailing: ":", with: emoji)
    }

    private mutating func replace(original: String, trailing: String, with value: String) -> TypingEdit {
        pending = Fix(original: original, trailing: trailing, inserted: value)
        return TypingEdit(deleteCount: original.count, insert: value)
    }

    mutating func undoLabel(before: String) -> String? {
        guard let fix = pending, before.hasSuffix(fix.inserted) else {
            pending = nil
            return nil
        }
        return fix.original.hasPrefix(":") ? fix.original + ":" : fix.original
    }

    /// Backspace removes the delimiter. Tapping Undo keeps it.
    mutating func undo(before: String, keepTrailing: Bool) -> TypingEdit? {
        let fix = pending
        reset()
        guard let fix, before.hasSuffix(fix.inserted) else { return nil }
        if !keepTrailing { rejected = TextContext.currentWord(fix.original) }
        return TypingEdit(deleteCount: fix.inserted.count,
                          insert: fix.original + (keepTrailing ? fix.trailing : ""))
    }
}

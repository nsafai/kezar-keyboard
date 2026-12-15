import XCTest

final class TypingEngineTests: XCTestCase {
    private var engine = TypingEngine()

    private func space(_ text: String, at time: TimeInterval = 1) -> String {
        let edit = engine.commit(before: text, trailing: " ", at: time, replacement: AutoFix.fix)
        return String(text.dropLast(edit.deleteCount)) + edit.insert
    }

    func testRejectingFixSurvivesImmediateRecommit() {
        let fixed = space("I dont")
        XCTAssertEqual(fixed, "I don't ")
        XCTAssertEqual(engine.undoLabel(before: fixed), "dont")
        let edit = engine.undo(before: fixed, keepTrailing: false)
        XCTAssertEqual(edit, TypingEdit(deleteCount: 6, insert: "dont"))
        XCTAssertEqual(space("I dont"), "I dont ")
        XCTAssertEqual(space("I dont dont"), "I dont don't ")
    }

    func testBarUndoRestoresPunctuation() {
        let edit = engine.commit(before: "im", trailing: "!", at: 1, replacement: AutoFix.fix)
        XCTAssertEqual(edit.insert, "I'm!")
        XCTAssertEqual(engine.undo(before: edit.insert, keepTrailing: true),
                       TypingEdit(deleteCount: 4, insert: "im!"))
    }

    func testShortcodePreservesCaseAndDeletesOneGrapheme() {
        let edit = engine.convertShortcode(original: ":Wave", emoji: "👋🏽")
        XCTAssertEqual(edit.deleteCount, 5)
        XCTAssertEqual(engine.undoLabel(before: edit.insert), ":Wave:")
        XCTAssertEqual(engine.undo(before: edit.insert, keepTrailing: false),
                       TypingEdit(deleteCount: 1, insert: ":Wave"))
    }

    func testRapidSpacesOnly() {
        XCTAssertEqual(space(space("hello"), at: 1.3), "hello. ")
        XCTAssertEqual(space(space("hello"), at: 2), "hello  ")
    }

    func testCursorMovementCancelsDoubleSpace() {
        _ = space("hello")
        engine.reset()
        XCTAssertEqual(space("there ", at: 1.2), "there  ")
    }

    func testFieldSwitchCancelsUndoEvenWithSameSuffix() {
        let fixed = space("dont")
        engine.reset()
        XCTAssertNil(engine.undo(before: fixed, keepTrailing: false))
    }

    func testUnexpectedContextDiscardsUndo() {
        let fixed = space("dont")
        XCTAssertNil(engine.undoLabel(before: "elsewhere"))
        XCTAssertNil(engine.undo(before: fixed, keepTrailing: true))
    }

    func testCommitLeavesStructuredTokensAlone() {
        for token in ["@dont", "foo_im", "abc123i", "/dont", "#im", "foo-im", "a@b.im",
                      "https://example.org/dont", "site?q=im", ":im", "some.omw"] {
            for delimiter in [" ", "!", "\n"] {
                let edit = engine.commit(before: "see " + token, trailing: delimiter, at: 1) {
                    $0 == "omw" ? "On my way" : AutoFix.fix($0)
                }
                XCTAssertEqual(edit, TypingEdit(deleteCount: 0, insert: delimiter), token)
                XCTAssertNil(engine.undoLabel(before: token + delimiter))
            }
        }
    }

    func testFormattingStillWorksInProse() {
        for prefix in ["", "I ", "line\n", "(", "said “", "He said \""] {
            XCTAssertEqual(space(prefix + "dont"), prefix + "don't ")
        }
    }
}

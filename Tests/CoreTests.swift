import CoreGraphics
import XCTest

final class TextContextTests: XCTestCase {
    func testCurrentWord() {
        XCTAssertEqual(TextContext.currentWord("I think teh"), "teh")
        XCTAssertEqual(TextContext.currentWord("I dont"), "dont")
        XCTAssertEqual(TextContext.currentWord("hello "), "")
    }

    func testColonQueryOnlyStartsAWord() {
        XCTAssertEqual(TextContext.colonQuery("see you :tac"), "tac")
        XCTAssertEqual(TextContext.colonQuery(":party_p"), "party_p")
        XCTAssertNil(TextContext.colonQuery("meet at 7:30"))
        XCTAssertNil(TextContext.colonQuery("Note:"))
        XCTAssertNil(TextContext.colonQuery("re:thing"))
        XCTAssertNil(TextContext.colonQuery("hey :t"))
        XCTAssertEqual(TextContext.colonQuery("hey :+1"), "+1")
        XCTAssertEqual(TextContext.colonQuery(":-1"), "-1")
        XCTAssertNil(TextContext.colonQuery(":30"))
        XCTAssertNil(TextContext.colonQuery("hey :+1 "))
    }

    func testSentenceStart() {
        XCTAssertTrue(TextContext.startsSentence(""))
        XCTAssertTrue(TextContext.startsSentence("Done. "))
        XCTAssertTrue(TextContext.startsSentence("Done!  "))
        XCTAssertTrue(TextContext.startsSentence("line\n"))
        XCTAssertFalse(TextContext.startsSentence("hello "))
        XCTAssertFalse(TextContext.startsSentence("Done."))
    }

    func testDoubleSpacePeriod() {
        XCTAssertTrue(TextContext.allowsDoubleSpacePeriod("see you "))
        XCTAssertFalse(TextContext.allowsDoubleSpacePeriod("see you. "))
        XCTAssertFalse(TextContext.allowsDoubleSpacePeriod("see you  "))
    }
}

final class AutoFixTests: XCTestCase {
    func testAddsApostrophesAndCapitals() {
        XCTAssertEqual(AutoFix.fix("dont"), "don't")
        XCTAssertEqual(AutoFix.fix("Dont"), "Don't")
        XCTAssertEqual(AutoFix.fix("im"), "I'm")
        XCTAssertEqual(AutoFix.fix("i"), "I")
        XCTAssertEqual(AutoFix.fix("i'll"), "I'll")
    }

    func testLeavesRealWordsAlone() {
        for word in ["well", "were", "its", "ill", "hell", "shell", "wed", "shed", "lets", "cant", "wont", "id", "I", "don't"] {
            XCTAssertNil(AutoFix.fix(word), word)
        }
    }
}

final class FrecencyTests: XCTestCase {
    func testPresentationAliasesShareUsageAndStarterSlot() {
        var f = Frecency()
        f.record("👍", at: 0)
        f.record("👍\u{FE0F}", at: 0)
        f.record("👍🏽", at: 0)
        XCTAssertEqual(f.score("👍", at: 0), 2)
        XCTAssertEqual(f.score("👍🏽", at: 0), 1)
        XCTAssertEqual(f.top(3, at: 0, fillingWith: ["👍", "✅"]), ["👍\u{FE0F}", "👍🏽", "✅"])
        XCTAssertEqual(Emoji.identity("👩‍💻"), "👩‍💻")
    }

    func testLegacyHistoryMergesWithDecayAndPreservesDisplay() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let old = """
        {"entries":{"❤":{"score":2,"last":0},"❤️":{"score":1,"last":604800}}}
        """
        defaults.set(Data(old.utf8), forKey: "emojiFrecency")
        let f = Frecency.load(from: defaults)
        XCTAssertEqual(f.top(8, at: 604800), ["❤️"])
        XCTAssertEqual(f.score("❤", at: 604800), 2, accuracy: 0.0001)
        f.save(to: defaults)
        XCTAssertEqual(Frecency.load(from: defaults), f)
    }

    func testRecentBeatsOldFrequent() {
        var f = Frecency()
        let week: TimeInterval = 7 * 24 * 3600
        for _ in 0..<3 { f.record("🍕", at: 0) }
        f.record("🌮", at: 4 * week)
        f.record("🌮", at: 4 * week)
        XCTAssertEqual(f.top(2, at: 4 * week), ["🌮", "🍕"])
    }

    func testFrequentBeatsOnce() {
        var f = Frecency()
        f.record("🎉", at: 100)
        f.record("👍", at: 50)
        f.record("👍", at: 60)
        XCTAssertEqual(f.top(1, at: 100), ["👍"])
    }
}

final class KeyLayoutTests: XCTestCase {
    let size = CGSize(width: 390, height: 216)

    func testEveryPointHitsTheNearestDrawnKey() {
        let keys = KeyLayout.keys(for: .letters, size: size, metrics: .portrait, showsNextKeyboard: false)
        let q = keys.firstIndex { $0.action == .character("q") }!
        let w = keys.firstIndex { $0.action == .character("w") }!
        let gapMid = CGPoint(x: (keys[q].frame.maxX + keys[w].frame.minX) / 2, y: keys[q].frame.midY)
        XCTAssertEqual(KeyLayout.hit(CGPoint(x: gapMid.x - 0.5, y: gapMid.y), in: keys), q)
        XCTAssertEqual(KeyLayout.hit(CGPoint(x: gapMid.x + 0.5, y: gapMid.y), in: keys), w)
        XCTAssertEqual(KeyLayout.hit(CGPoint(x: 0, y: 0), in: keys), q)
    }

    func testRowsFitTheWidth() {
        for layer in [Layer.letters, .numbers, .symbols] {
            for key in KeyLayout.keys(for: layer, size: size, metrics: .portrait, showsNextKeyboard: true) {
                XCTAssertGreaterThanOrEqual(key.frame.minX, 0)
                XCTAssertLessThanOrEqual(key.frame.maxX, size.width + 0.01)
            }
        }
    }
}

private struct FakeChecker: SpellChecking {
    func isMisspelled(_ word: String) -> Bool { word.lowercased() == "teh" }
    func guesses(for word: String) -> [String] { ["the", "tea", "ten"] }
    func completions(for word: String) -> [String] { [word + "s"] }
}

final class SuggestionTests: XCTestCase {
    func testMisspellingIsSuggestedNotApplied() {
        let engine = SuggestionEngine(checker: FakeChecker())
        XCTAssertEqual(engine.typing("teh", spellCheck: true), .typing(word: "teh", misspelled: true, candidates: ["the", "tea"]))
        XCTAssertNil(engine.replacementOnCommit("teh"))
    }

    func testTextReplacementApplies() {
        var engine = SuggestionEngine(checker: FakeChecker())
        engine.lexicon = [LexiconEntry(input: "omw", output: "On my way!"), LexiconEntry(input: "Will", output: "Will")]
        XCTAssertEqual(engine.replacementOnCommit("omw"), "On my way!")
        XCTAssertNil(engine.replacementOnCommit("will"))
    }
}

final class EmojiCatalogTests: XCTestCase {
    let json = """
    {"groups":["Smileys","Food"],"emoji":[
      {"e":"😀","g":0,"v":1,"n":"grinning face","s":["grinning"],"k":["happy"]},
      {"e":"🎉","g":0,"v":0.6,"n":"party popper","s":["tada"],"k":["celebrate","party"]},
      {"e":"🌮","g":1,"v":1,"n":"taco","s":["taco"],"k":["mexican"]},
      {"e":"🫎","g":1,"v":99,"n":"future thing","s":["future"],"k":[]}
    ]}
    """

    func testSearchAndExact() throws {
        let catalog = try EmojiCatalog(data: Data(json.utf8), maxVersion: 17)
        XCTAssertEqual(catalog.search("tac", limit: 5).map(\.character), ["🌮"])
        XCTAssertEqual(catalog.search("part", limit: 5).map(\.character), ["🎉"])
        XCTAssertEqual(catalog.exact("tada")?.character, "🎉")
        XCTAssertEqual(catalog.exact("party_popper")?.character, "🎉")
        XCTAssertNil(catalog.exact("future"))
    }

    func testPresentationVariantsResolveToSameEmoji() throws {
        let fixture = """
        {"groups":["People"],"emoji":[
          {"e":"👍\u{FE0F}","g":0,"v":1,"n":"thumb","s":["+1"],"k":[],"t":["👍🏽"]},
          {"e":"✅\u{FE0F}","g":0,"v":1,"n":"check","s":[],"k":[]}
        ]}
        """
        let catalog = try EmojiCatalog(data: Data(fixture.utf8), maxVersion: 17)
        XCTAssertEqual(catalog.emoji(for: "👍")?.skinTones, ["👍🏽"])
        XCTAssertEqual(catalog.emoji(for: "✅")?.name, "check")
        XCTAssertEqual(catalog.emoji(for: "👍🏽")?.name, "thumb")
    }
}

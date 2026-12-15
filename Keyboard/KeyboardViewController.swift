import UIKit

final class KeyboardViewController: UIInputViewController {
    private struct Fix {
        let original: String
        let trailing: String
        let inserted: String
    }

    private static let barHeight: CGFloat = 44
    private static let starterEmoji = ["👍", "😂", "❤️", "🙏", "🎉", "😭", "🔥", "👀", "😊", "😅", "🤔", "😍", "💯", "✅", "🙌"]

    private let bar = SuggestionBarView()
    private let keyboard = KeyboardView()
    private let emojiPanel = EmojiPanelView()
    private var keysHeight: NSLayoutConstraint?

    private let checker = TextChecker()
    private lazy var engine = SuggestionEngine(checker: checker)
    private var catalog: EmojiCatalog?
    private var frecency = Frecency.load(from: .standard)
    private var tones = UserDefaults.standard.dictionary(forKey: "emojiTones") as? [String: String] ?? [:]

    private var layer: Layer = .letters { didSet { keyboard.layerKind = layer } }
    private var shift: ShiftState = .off { didSet { keyboard.shift = shift } }
    private var showingEmoji = false
    private var emojiTitle = ""
    private var pendingFix: Fix?
    private var suppressedWord: String?
    private var lastActionWasSpace = false
    private var lastShiftTap: TimeInterval = 0
    private var lastKeyboardType: UIKeyboardType?
    private var theme = Theme(dark: false)

    private var proxy: UITextDocumentProxy { textDocumentProxy }
    private var before: String { proxy.documentContextBeforeInput ?? "" }
    private var now: TimeInterval { Date().timeIntervalSince1970 }

    private static var supportedEmojiVersion: Double {
        if #available(iOS 26.4, *) { return 17.0 }
        if #available(iOS 18.4, *) { return 16.0 }
        return 15.1
    }

    // MARK: Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.clipsToBounds = false
        for subview in [bar, emojiPanel, keyboard] as [UIView] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
        }
        let keysHeight = keyboard.heightAnchor.constraint(equalToConstant: KeyLayout.height(metrics: .portrait))
        let total = view.heightAnchor.constraint(equalToConstant: Self.barHeight + KeyLayout.height(metrics: .portrait))
        total.priority = UILayoutPriority(999)
        self.keysHeight = keysHeight
        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: view.topAnchor),
            bar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bar.heightAnchor.constraint(equalToConstant: Self.barHeight),
            keyboard.topAnchor.constraint(equalTo: bar.bottomAnchor),
            keyboard.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            keyboard.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            keyboard.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            keysHeight,
            total,
            emojiPanel.topAnchor.constraint(equalTo: keyboard.topAnchor),
            emojiPanel.leadingAnchor.constraint(equalTo: keyboard.leadingAnchor),
            emojiPanel.trailingAnchor.constraint(equalTo: keyboard.trailingAnchor),
            emojiPanel.bottomAnchor.constraint(equalTo: keyboard.bottomAnchor),
        ])
        emojiPanel.isHidden = true
        keyboard.delegate = self
        bar.delegate = self
        emojiPanel.delegate = self

        requestSupplementaryLexicon { [weak self] lexicon in
            let entries = lexicon.entries.map { LexiconEntry(input: $0.userInput, output: $0.documentText) }
            DispatchQueue.main.async {
                self?.engine.lexicon = entries
                self?.refreshBar()
            }
        }
        loadCatalog()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        configureForField()
        autoShift()
        refreshBar()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        let landscape = traitCollection.verticalSizeClass == .compact
        let metrics: KeyMetrics = landscape ? .landscape : .portrait
        if keyboard.metrics.rowHeight != metrics.rowHeight {
            keyboard.metrics = metrics
            emojiPanel.metrics = metrics
            keysHeight?.constant = KeyLayout.height(metrics: metrics)
        }
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        configureForField()
        autoShift()
        refreshBar()
    }

    override func selectionDidChange(_ textInput: UITextInput?) {
        super.selectionDidChange(textInput)
        refreshBar()
    }

    private func loadCatalog() {
        let maxVersion = Self.supportedEmojiVersion
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let url = Bundle(for: KeyboardViewController.self).url(forResource: "emoji", withExtension: "json"),
                  let data = try? Data(contentsOf: url),
                  let catalog = try? EmojiCatalog(data: data, maxVersion: maxVersion) else { return }
            DispatchQueue.main.async {
                self?.catalog = catalog
                self?.refreshBar()
            }
        }
    }

    private func configureForField() {
        let dark = proxy.keyboardAppearance == .dark || traitCollection.userInterfaceStyle == .dark
        theme = Theme(dark: dark)
        keyboard.theme = theme
        emojiPanel.theme = theme
        keyboard.showsNextKeyboard = needsInputModeSwitchKey
        emojiPanel.showsNextKeyboard = needsInputModeSwitchKey
        keyboard.returnTitle = Self.returnTitle(proxy.returnKeyType ?? .default)

        let type = proxy.keyboardType ?? .default
        if type != lastKeyboardType {
            lastKeyboardType = type
            let numeric: [UIKeyboardType] = [.numberPad, .decimalPad, .phonePad, .asciiCapableNumberPad, .numbersAndPunctuation]
            layer = numeric.contains(type) ? .numbers : .letters
            showEmoji(false)
        }
    }

    private static func returnTitle(_ type: UIReturnKeyType) -> String {
        switch type {
        case .go: return "go"
        case .google, .yahoo, .search: return "search"
        case .join: return "join"
        case .next: return "next"
        case .route: return "route"
        case .send: return "send"
        case .done: return "done"
        case .continue: return "continue"
        case .emergencyCall: return "call"
        default: return "return"
        }
    }

    // MARK: Field rules

    private var plainField: Bool {
        let type = proxy.keyboardType ?? .default
        return type == .emailAddress || type == .URL
    }

    private var fixesAllowed: Bool { proxy.autocorrectionType != .no && !plainField }
    private var spellCheckAllowed: Bool { proxy.spellCheckingType != .no && !plainField }

    private func autoShift() {
        guard layer == .letters, shift != .locked else { return }
        switch proxy.autocapitalizationType ?? .sentences {
        case .none:
            shift = .off
        case .allCharacters:
            shift = .once
        case .words:
            shift = (before.last.map { $0.isWhitespace } ?? true) ? .once : .off
        default:
            shift = TextContext.startsSentence(before) ? .once : .off
        }
    }

    // MARK: Typing

    private func typeCharacter(_ c: String) {
        if c == ":", let query = TextContext.colonQuery(before), let emoji = catalog?.exact(query) {
            let shown = tones[emoji.character] ?? emoji.character
            deleteBackward(count: query.count + 1)
            proxy.insertText(shown)
            pendingFix = Fix(original: ":" + query, trailing: ":", inserted: shown)
            record(shown)
            return
        }
        let text = layer == .letters && shift != .off ? c.uppercased() : c
        let startsColonQuery = c == ":" && (before.last.map { $0.isWhitespace } ?? true)
        if startsColonQuery {
            proxy.insertText(text)
            pendingFix = nil
            layer = .letters
            shift = .off
            refreshBar()
            return
        }
        if layer != .letters, ".,!?;:".contains(c) {
            commitWord(trailing: text)
        } else {
            proxy.insertText(text)
            pendingFix = nil
        }
        if layer != .letters, c == "'" { layer = .letters }
        if shift == .once { shift = .off }
        autoShift()
    }

    private func typeSpace() {
        if lastActionWasSpace, TextContext.allowsDoubleSpacePeriod(before) {
            proxy.deleteBackward()
            proxy.insertText(". ")
            pendingFix = nil
            lastActionWasSpace = false
        } else {
            commitWord(trailing: " ")
            lastActionWasSpace = true
        }
        if layer != .letters { layer = .letters }
        autoShift()
    }

    /// Finishes the word before the cursor. Only formatting fixes and your own Text Replacements
    /// happen here; spelling is never changed without a tap.
    private func commitWord(trailing: String) {
        let word = TextContext.currentWord(before)
        defer { suppressedWord = nil }
        if fixesAllowed, !word.isEmpty, word != suppressedWord, let replacement = engine.replacementOnCommit(word) {
            deleteBackward(count: word.count)
            proxy.insertText(replacement + trailing)
            pendingFix = Fix(original: word, trailing: trailing, inserted: replacement + trailing)
        } else {
            proxy.insertText(trailing)
            pendingFix = nil
        }
    }

    private func delete() {
        if let fix = pendingFix, before.hasSuffix(fix.inserted) {
            deleteBackward(count: fix.inserted.count)
            proxy.insertText(fix.original)
            suppressedWord = TextContext.currentWord(fix.original)
            pendingFix = nil
        } else {
            pendingFix = nil
            proxy.deleteBackward()
        }
        autoShift()
    }

    private func deleteWord() {
        pendingFix = nil
        let text = before
        guard !text.isEmpty else { return proxy.deleteBackward() }
        let spaces = text.reversed().prefix(while: { $0.isWhitespace }).count
        let word = text.reversed().dropFirst(spaces).prefix(while: { !$0.isWhitespace }).count
        deleteBackward(count: max(1, spaces + word))
        autoShift()
    }

    private func deleteBackward(count: Int) {
        for _ in 0..<count { proxy.deleteBackward() }
    }

    private func tapShift() {
        let time = now
        if shift == .locked {
            shift = .off
        } else if time - lastShiftTap < 0.35 {
            shift = .locked
        } else {
            shift = shift == .off ? .once : .off
        }
        lastShiftTap = time
    }

    private func record(_ emoji: String) {
        frecency.record(emoji, at: now)
        frecency.save(to: .standard)
    }

    private func showEmoji(_ show: Bool) {
        guard show != showingEmoji else { return }
        showingEmoji = show
        emojiPanel.isHidden = !show
        keyboard.isHidden = show
        if show {
            emojiPanel.reload(catalog: catalog, frequent: frequentEmoji(32), tones: tones)
        }
        refreshBar()
    }

    // MARK: Bar

    private func frequentEmoji(_ limit: Int) -> [String] {
        var emoji = frecency.top(limit, at: now)
        for starter in Self.starterEmoji where emoji.count < limit && !emoji.contains(starter) {
            emoji.append(starter)
        }
        return emoji
    }

    private func refreshBar() {
        if showingEmoji {
            return bar.show(.title(emojiTitle), theme: theme)
        }
        let text = before
        if let fix = pendingFix {
            if text.hasSuffix(fix.inserted) {
                let shown = fix.trailing == ":" ? fix.original + ":" : fix.original
                return bar.show(.undo(original: shown), theme: theme)
            }
            pendingFix = nil
        }
        if let query = TextContext.colonQuery(text) {
            let ranking = frecency
            let time = now
            let matches = catalog?.search(query, limit: 8) { ranking.score($0, at: time) }
                .map { tones[$0.character] ?? $0.character } ?? []
            return bar.show(matches.isEmpty ? .empty : .colon(matches), theme: theme)
        }
        let word = TextContext.currentWord(text)
        if word.isEmpty {
            return bar.show(.emoji(frequentEmoji(8)), theme: theme)
        }
        bar.show(fixesAllowed || spellCheckAllowed ? engine.typing(word, spellCheck: spellCheckAllowed) : .empty, theme: theme)
    }
}

extension KeyboardViewController: KeyboardViewDelegate {
    func keyboardView(_ view: KeyboardView, didTrigger action: KeyAction) {
        if action != .space { lastActionWasSpace = false }
        switch action {
        case let .character(c): typeCharacter(c)
        case .space: typeSpace()
        case .returnKey:
            commitWord(trailing: "\n")
            autoShift()
        case .delete: delete()
        case .shift: tapShift()
        case let .layer(next):
            layer = next
            autoShift()
        case .emoji: showEmoji(true)
        case .nextKeyboard: advanceToNextInputMode()
        }
        refreshBar()
    }

    func keyboardView(_ view: KeyboardView, didChooseAccent text: String) {
        lastActionWasSpace = false
        pendingFix = nil
        proxy.insertText(text)
        if shift == .once { shift = .off }
        autoShift()
        refreshBar()
    }

    func keyboardView(_ view: KeyboardView, repeatDeleteWholeWord wholeWord: Bool) {
        if wholeWord { deleteWord() } else { delete() }
        refreshBar()
    }

    func keyboardView(_ view: KeyboardView, moveCursorBy offset: Int) {
        pendingFix = nil
        proxy.adjustTextPosition(byCharacterOffset: offset)
        refreshBar()
    }
}

extension KeyboardViewController: SuggestionBarDelegate {
    func suggestionBar(_ bar: SuggestionBarView, didPick pick: SuggestionBarView.Pick) {
        lastActionWasSpace = false
        switch pick {
        case let .keepTyped(word):
            if spellCheckAllowed, checker.isMisspelled(word) { checker.learn(word) }
            proxy.insertText(" ")
            pendingFix = nil
        case let .word(replacement):
            deleteBackward(count: TextContext.currentWord(before).count)
            proxy.insertText(replacement + " ")
            pendingFix = nil
        case let .emoji(emoji):
            proxy.insertText(emoji)
            record(emoji)
        case let .colonEmoji(emoji):
            if let query = TextContext.colonQuery(before) { deleteBackward(count: query.count + 1) }
            proxy.insertText(emoji)
            record(emoji)
        case .undo:
            if let fix = pendingFix, before.hasSuffix(fix.inserted) {
                deleteBackward(count: fix.inserted.count)
                proxy.insertText(fix.original + fix.trailing)
            }
            pendingFix = nil
        }
        autoShift()
        refreshBar()
    }
}

extension KeyboardViewController: EmojiPanelDelegate {
    func emojiPanel(_ panel: EmojiPanelView, didPick emoji: String, base: String) {
        pendingFix = nil
        proxy.insertText(emoji)
        record(emoji)
        guard catalog?.emoji(for: base)?.skinTones != nil else { return }
        let chosen = emoji == base ? nil : emoji
        if tones[base] != chosen {
            tones[base] = chosen
            UserDefaults.standard.set(tones, forKey: "emojiTones")
            panel.setTone(emoji, for: base)
        }
    }

    func emojiPanel(_ panel: EmojiPanelView, didSwitchTo next: Layer) {
        layer = next
        showEmoji(false)
        autoShift()
        refreshBar()
    }

    func emojiPanelDidDelete(_ panel: EmojiPanelView) {
        delete()
    }

    func emojiPanel(_ panel: EmojiPanelView, didShowSection title: String) {
        emojiTitle = title
        if showingEmoji { bar.show(.title(title), theme: theme) }
    }
}

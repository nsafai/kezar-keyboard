import UIKit

protocol KeyboardViewDelegate: AnyObject {
    func keyboardView(_ view: KeyboardView, didTrigger action: KeyAction)
    func keyboardView(_ view: KeyboardView, didChooseAccent text: String)
    func keyboardView(_ view: KeyboardView, repeatDeleteWholeWord wholeWord: Bool)
    func keyboardView(_ view: KeyboardView, moveCursorBy offset: Int)
}

/// Draws the keys and turns touches into actions. A touch always belongs to the nearest drawn
/// key (see `KeyLayout.hit`), and nothing about that changes with what you typed before.
final class KeyboardView: UIView {
    weak var delegate: KeyboardViewDelegate?

    var theme = Theme(dark: false) { didSet { if oldValue != theme { refreshCaps() } } }
    var layerKind: Layer = .letters { didSet { if oldValue != layerKind { rebuild() } } }
    var shift: ShiftState = .off { didSet { if oldValue != shift { refreshCaps() } } }
    var returnTitle = "return" { didSet { if oldValue != returnTitle { refreshCaps() } } }
    var showsNextKeyboard = false { didSet { if oldValue != showsNextKeyboard { rebuild() } } }
    var metrics = KeyMetrics.portrait { didSet { rebuild() } }

    private var keys: [PlacedKey] = []
    private var caps: [KeyCapView] = []
    private var builtSize: CGSize = .zero
    private let popup = KeyPopupView()
    private var tracked: [ObjectIdentifier: Tracked] = [:]
    private var pressedIndexes: Set<Int> { Set(tracked.values.map(\.keyIndex)) }
    private var cursorMode = false { didSet { if oldValue != cursorMode { refreshCaps() } } }

    private static let longPress: TimeInterval = 0.4
    private static let cursorPress: TimeInterval = 0.3
    private static let repeatInterval: TimeInterval = 0.09
    private static let wordDeleteAfter = 12
    private static let pointsPerCharacter: CGFloat = 9

    private final class Tracked {
        enum Mode: Equatable { case tap, accents([String]), cursor, deleting }
        var keyIndex: Int
        var start: CGPoint
        var mode: Mode = .tap
        var timer: Timer?
        var lastX: CGFloat
        var repeats = 0

        init(keyIndex: Int, start: CGPoint) {
            self.keyIndex = keyIndex
            self.start = start
            self.lastX = start.x
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        clipsToBounds = false
        popup.isHidden = true
        addSubview(popup)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.size != builtSize { rebuild() }
    }

    private func rebuild() {
        builtSize = bounds.size
        cancelAllTouches()
        keys = KeyLayout.keys(for: layerKind, size: bounds.size, metrics: metrics, showsNextKeyboard: showsNextKeyboard)
        caps.forEach { $0.removeFromSuperview() }
        caps = keys.map { key in
            let cap = KeyCapView(frame: key.frame)
            insertSubview(cap, belowSubview: popup)
            return cap
        }
        refreshCaps()
    }

    private func refreshCaps() {
        let pressed = pressedIndexes
        for (index, key) in keys.enumerated() where index < caps.count {
            let (title, symbol) = face(for: key.action)
            caps[index].configure(
                title: title,
                symbol: symbol,
                function: isFunction(key.action),
                pressed: pressed.contains(index) && !isCharacter(key.action),
                hidden: cursorMode,
                theme: theme
            )
            caps[index].alpha = cursorMode ? 0.6 : 1
        }
    }

    private func face(for action: KeyAction) -> (String?, String?) {
        switch action {
        case let .character(c):
            return (layerKind == .letters && shift != .off ? c.uppercased() : c, nil)
        case .shift:
            switch shift {
            case .off: return (nil, "shift")
            case .once: return (nil, "shift.fill")
            case .locked: return (nil, "capslock.fill")
            }
        case .delete: return (nil, "delete.left")
        case .space: return ("space", nil)
        case .returnKey: return (returnTitle, nil)
        case .layer(.letters): return ("ABC", nil)
        case .layer(.numbers): return ("123", nil)
        case .layer(.symbols): return ("#+=", nil)
        case .emoji: return (nil, "face.smiling")
        case .nextKeyboard: return (nil, "globe")
        }
    }

    private func isCharacter(_ action: KeyAction) -> Bool {
        if case .character = action { return true }
        return action == .space
    }

    private func isFunction(_ action: KeyAction) -> Bool {
        switch action {
        case .character, .space: return false
        case .shift: return shift == .off
        default: return true
        }
    }

    // MARK: Touches

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            commitPendingTaps()
            let point = touch.location(in: self)
            guard let index = KeyLayout.hit(point, in: keys) else { continue }
            let state = Tracked(keyIndex: index, start: point)
            tracked[ObjectIdentifier(touch)] = state
            began(state)
        }
        refreshCaps()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let state = tracked[ObjectIdentifier(touch)] else { continue }
            moved(state, to: touch.location(in: self))
        }
        refreshCaps()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let state = tracked.removeValue(forKey: ObjectIdentifier(touch)) else { continue }
            ended(state, commit: true)
        }
        refreshCaps()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let state = tracked.removeValue(forKey: ObjectIdentifier(touch)) else { continue }
            ended(state, commit: false)
        }
        refreshCaps()
    }

    /// Fast typing overlaps touches. When a new finger lands, earlier plain taps are typed first,
    /// so letters always come out in the order the keys were pressed.
    private func commitPendingTaps() {
        for (id, state) in tracked where state.mode == .tap {
            tracked[id] = nil
            ended(state, commit: true)
        }
    }

    private func began(_ state: Tracked) {
        let action = keys[state.keyIndex].action
        switch action {
        case let .character(c):
            showPreview(for: state.keyIndex)
            if KeyLayout.accents[c.lowercased()] != nil {
                state.timer = schedule(Self.longPress) { [weak self, weak state] in
                    guard let self, let state else { return }
                    self.showAccents(for: state)
                }
            }
        case .delete:
            delegate?.keyboardView(self, didTrigger: .delete)
            state.timer = schedule(Self.longPress) { [weak self, weak state] in
                guard let self, let state else { return }
                state.mode = .deleting
                state.timer = Timer.scheduledTimer(withTimeInterval: Self.repeatInterval, repeats: true) { [weak self, weak state] _ in
                    guard let self, let state else { return }
                    state.repeats += 1
                    self.delegate?.keyboardView(self, repeatDeleteWholeWord: state.repeats > Self.wordDeleteAfter)
                }
            }
        case .shift:
            delegate?.keyboardView(self, didTrigger: .shift)
        case .space:
            state.timer = schedule(Self.cursorPress) { [weak self, weak state] in
                guard let self, let state else { return }
                self.enterCursorMode(state)
            }
        default:
            break
        }
    }

    private func moved(_ state: Tracked, to point: CGPoint) {
        switch state.mode {
        case .tap:
            let action = keys[state.keyIndex].action
            if action == .space {
                if abs(point.x - state.start.x) > 20 { enterCursorMode(state) }
                return
            }
            guard case .character = action, let index = KeyLayout.hit(point, in: keys),
                  index != state.keyIndex, case .character = keys[index].action else { return }
            state.timer?.invalidate()
            state.keyIndex = index
            state.start = point
            began(state)
        case let .accents(options):
            let width = popup.bounds.width / CGFloat(max(options.count, 1))
            popup.select(Int(floor((point.x - popup.frame.minX) / width)))
        case .cursor:
            let delta = point.x - state.lastX
            let steps = Int(delta / Self.pointsPerCharacter)
            if steps != 0 {
                state.lastX += CGFloat(steps) * Self.pointsPerCharacter
                delegate?.keyboardView(self, moveCursorBy: steps)
            }
        case .deleting:
            break
        }
    }

    private func ended(_ state: Tracked, commit: Bool) {
        state.timer?.invalidate()
        popup.isHidden = true
        switch state.mode {
        case .tap:
            let action = keys[state.keyIndex].action
            if commit, action != .delete, action != .shift {
                delegate?.keyboardView(self, didTrigger: action)
            }
        case let .accents(options):
            if commit, options.indices.contains(popup.selected) {
                delegate?.keyboardView(self, didChooseAccent: options[popup.selected])
            }
        case .cursor:
            cursorMode = false
        case .deleting:
            break
        }
    }

    private func cancelAllTouches() {
        for state in tracked.values { state.timer?.invalidate() }
        tracked.removeAll()
        popup.isHidden = true
        cursorMode = false
    }

    private func schedule(_ delay: TimeInterval, _ block: @escaping () -> Void) -> Timer {
        let timer = Timer(timeInterval: delay, repeats: false) { _ in block() }
        RunLoop.main.add(timer, forMode: .common)
        return timer
    }

    // MARK: Popups

    private func showPreview(for index: Int) {
        guard case let .character(c) = keys[index].action else { return }
        let frame = keys[index].frame
        let width = frame.width + 12
        let height = frame.height + 8
        popup.frame = CGRect(x: frame.midX - width / 2, y: frame.minY - height - 4, width: width, height: height)
        popup.show(options: [face(for: .character(c)).0 ?? c], selected: 0, theme: theme)
    }

    private func showAccents(for state: Tracked) {
        guard case let .character(c) = keys[state.keyIndex].action,
              let variants = KeyLayout.accents[c.lowercased()] else { return }
        let upper = layerKind == .letters && shift != .off
        let options = ([c] + variants).map { upper ? $0.uppercased() : $0 }
        state.mode = .accents(options)
        let key = keys[state.keyIndex].frame
        let optionWidth = key.width + 4
        let width = optionWidth * CGFloat(options.count)
        let x = min(max(0, key.minX - 2), bounds.width - width)
        popup.frame = CGRect(x: x, y: key.minY - key.height - 12, width: width, height: key.height + 8)
        popup.show(options: options, selected: 0, theme: theme)
    }

    private func enterCursorMode(_ state: Tracked) {
        guard state.mode == .tap else { return }
        state.timer?.invalidate()
        state.mode = .cursor
        cursorMode = true
    }
}

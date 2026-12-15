import CoreGraphics

enum Layer: Equatable {
    case letters, numbers, symbols
}

enum ShiftState: Equatable {
    case off, once, locked
}

enum KeyAction: Equatable {
    case character(String)
    case shift
    case delete
    case space
    case returnKey
    case layer(Layer)
    case emoji
    case nextKeyboard
}

struct PlacedKey: Equatable {
    let action: KeyAction
    let frame: CGRect
}

struct KeyMetrics {
    var rowHeight: CGFloat = 54
    var keyHeight: CGFloat = 42
    var gap: CGFloat = 6
    var sideInset: CGFloat = 3
    var topInset: CGFloat = 0

    static let portrait = KeyMetrics()
    static let landscape = KeyMetrics(rowHeight: 40, keyHeight: 33, gap: 6, sideInset: 3)
}

/// Key geometry. The drawn keys are the whole truth: `hit` gives every point to the nearest
/// drawn key, so each key owns half of the gap around it and nothing is resized behind the scenes.
enum KeyLayout {
    private enum Item {
        case key(KeyAction, units: CGFloat)
        case flexKey(KeyAction)
        case spacer
    }

    static let accents: [String: [String]] = [
        "a": ["à", "á", "â", "ä", "æ", "ã", "å", "ā"],
        "c": ["ç", "ć", "č"],
        "e": ["è", "é", "ê", "ë", "ē", "ė", "ę"],
        "i": ["î", "ï", "í", "ī", "į", "ì"],
        "l": ["ł"],
        "n": ["ñ", "ń"],
        "o": ["ô", "ö", "ò", "ó", "œ", "ø", "ō", "õ"],
        "s": ["ß", "ś", "š"],
        "u": ["û", "ü", "ù", "ú", "ū"],
        "y": ["ÿ"],
        "z": ["ž", "ź", "ż"],
        "$": ["€", "£", "¥", "₩", "¢"],
        "?": ["¿"],
        "!": ["¡"],
    ]

    static func keys(for layer: Layer, size: CGSize, metrics: KeyMetrics, showsNextKeyboard: Bool) -> [PlacedKey] {
        let rows = items(for: layer, showsNextKeyboard: showsNextKeyboard)
        let width = size.width - metrics.sideInset * 2
        let unit = (width - metrics.gap * 9) / 10
        var placed: [PlacedKey] = []
        for (rowIndex, row) in rows.enumerated() {
            let y = metrics.topInset + CGFloat(rowIndex) * metrics.rowHeight + (metrics.rowHeight - metrics.keyHeight) / 2
            let fixed = row.reduce(CGFloat(0)) { total, item in
                if case let .key(_, units) = item { return total + units * unit }
                return total
            }
            let flexCount = row.filter { if case .key = $0 { return false } else { return true } }.count
            let gaps = CGFloat(row.count - 1) * metrics.gap
            let flexWidth = flexCount > 0 ? max(0, (width - fixed - gaps) / CGFloat(flexCount)) : 0
            var x = metrics.sideInset
            for item in row {
                switch item {
                case let .key(action, units):
                    let w = units * unit
                    placed.append(PlacedKey(action: action, frame: CGRect(x: x, y: y, width: w, height: metrics.keyHeight)))
                    x += w + metrics.gap
                case let .flexKey(action):
                    placed.append(PlacedKey(action: action, frame: CGRect(x: x, y: y, width: flexWidth, height: metrics.keyHeight)))
                    x += flexWidth + metrics.gap
                case .spacer:
                    x += flexWidth + metrics.gap
                }
            }
        }
        return placed
    }

    static func hit(_ point: CGPoint, in keys: [PlacedKey]) -> Int? {
        var best: (index: Int, distance: CGFloat)?
        for (index, key) in keys.enumerated() {
            let dx = max(key.frame.minX - point.x, 0, point.x - key.frame.maxX)
            let dy = max(key.frame.minY - point.y, 0, point.y - key.frame.maxY)
            let distance = dx * dx + dy * dy
            if best == nil || distance < best!.distance { best = (index, distance) }
        }
        return best?.index
    }

    static func height(metrics: KeyMetrics) -> CGFloat {
        metrics.topInset + metrics.rowHeight * 4
    }

    private static func characters(_ string: String) -> [Item] {
        string.map { .key(.character(String($0)), units: 1) }
    }

    private static func items(for layer: Layer, showsNextKeyboard: Bool) -> [[Item]] {
        let side: CGFloat = 1.3
        switch layer {
        case .letters:
            return [
                characters("qwertyuiop"),
                [.spacer] + characters("asdfghjkl") + [.spacer],
                [.key(.shift, units: side), .spacer] + characters("zxcvbnm") + [.spacer, .key(.delete, units: side)],
                bottomRow(switchTo: .numbers, showsNextKeyboard: showsNextKeyboard),
            ]
        case .numbers:
            return [
                characters("1234567890"),
                characters("-/:;()$&@\""),
                [.key(.layer(.symbols), units: side), .spacer] + punctuation() + [.spacer, .key(.delete, units: side)],
                bottomRow(switchTo: .letters, showsNextKeyboard: showsNextKeyboard),
            ]
        case .symbols:
            return [
                characters("[]{}#%^*+="),
                characters("_\\|~<>€£¥•"),
                [.key(.layer(.numbers), units: side), .spacer] + punctuation() + [.spacer, .key(.delete, units: side)],
                bottomRow(switchTo: .letters, showsNextKeyboard: showsNextKeyboard),
            ]
        }
    }

    private static func punctuation() -> [Item] {
        [".", ",", "?", "!", "'"].map { .key(.character($0), units: 1.4) }
    }

    private static func bottomRow(switchTo layer: Layer, showsNextKeyboard: Bool) -> [Item] {
        let side: CGFloat = showsNextKeyboard ? 1.15 : 1.3
        var row: [Item] = [.key(.layer(layer), units: side)]
        if showsNextKeyboard { row.append(.key(.nextKeyboard, units: side)) }
        row += [.key(.emoji, units: side), .flexKey(.space), .key(.returnKey, units: 2.4)]
        return row
    }
}

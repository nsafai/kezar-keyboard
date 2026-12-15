import UIKit

final class KeyCapView: UIView {
    private static let spokenNames = [
        "delete.left": "Delete", "shift": "Shift", "shift.fill": "Shift on",
        "capslock.fill": "Caps Lock", "face.smiling": "Emoji", "globe": "Next keyboard",
    ]

    private let label = UILabel()
    private let icon = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = true
        accessibilityTraits = .keyboardKey
        layer.cornerRadius = 5
        layer.cornerCurve = .continuous
        layer.shadowOffset = CGSize(width: 0, height: 1)
        layer.shadowOpacity = 1
        layer.shadowRadius = 0
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.6
        icon.contentMode = .center
        addSubview(label)
        addSubview(icon)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func configure(title: String?, symbol: String?, function: Bool, pressed: Bool, hidden: Bool, theme: Theme) {
        backgroundColor = theme.keyColor(function: function, pressed: pressed)
        layer.shadowColor = theme.keyShadow.cgColor
        let isLetter = title.map { $0.count == 1 } ?? false
        label.font = isLetter ? .systemFont(ofSize: 25) : .systemFont(ofSize: 16)
        label.text = hidden ? nil : title
        label.textColor = theme.text
        icon.image = hidden ? nil : symbol.flatMap {
            UIImage(systemName: $0, withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .regular))
        }
        icon.tintColor = theme.text
        accessibilityLabel = title ?? symbol.flatMap { Self.spokenNames[$0] } ?? symbol
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds.insetBy(dx: 2, dy: 0)
        icon.frame = bounds
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: layer.cornerRadius).cgPath
    }
}

/// The bubble above a pressed key, and the strip of accents on long-press.
final class KeyPopupView: UIView {
    private var labels: [UILabel] = []
    private var theme = Theme(dark: false)
    private(set) var selected = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        layer.cornerRadius = 8
        layer.cornerCurve = .continuous
        layer.shadowOffset = CGSize(width: 0, height: 1)
        layer.shadowOpacity = 1
        layer.shadowRadius = 2
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func show(options: [String], selected: Int, theme: Theme) {
        self.theme = theme
        backgroundColor = theme.key
        layer.shadowColor = theme.keyShadow.cgColor
        labels.forEach { $0.removeFromSuperview() }
        labels = options.map { text in
            let label = UILabel()
            label.text = text
            label.textAlignment = .center
            label.font = .systemFont(ofSize: options.count == 1 ? 32 : 24)
            label.layer.cornerRadius = 6
            label.layer.cornerCurve = .continuous
            label.clipsToBounds = true
            addSubview(label)
            return label
        }
        select(selected)
        isHidden = false
        setNeedsLayout()
    }

    func select(_ index: Int) {
        selected = max(0, min(index, labels.count - 1))
        for (i, label) in labels.enumerated() {
            let isSelected = labels.count > 1 && i == selected
            label.backgroundColor = isSelected ? theme.selection : .clear
            label.textColor = isSelected ? .white : theme.text
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard !labels.isEmpty else { return }
        let width = bounds.width / CGFloat(labels.count)
        for (i, label) in labels.enumerated() {
            label.frame = CGRect(x: CGFloat(i) * width, y: 0, width: width, height: bounds.height).insetBy(dx: 2, dy: 3)
        }
    }
}

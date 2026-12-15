import UIKit

protocol SuggestionBarDelegate: AnyObject {
    func suggestionBar(_ bar: SuggestionBarView, didPick pick: SuggestionBarView.Pick)
}

/// One strip with several jobs: suggestions while you type, the undo after a fix, emoji
/// matches for `:`, and your frequent emoji between words. It changes text only when tapped.
final class SuggestionBarView: UIView {
    enum Pick {
        case keepTyped(String)
        case word(String)
        case emoji(String)
        case colonEmoji(String)
        case undo
    }

    weak var delegate: SuggestionBarDelegate?
    private let stack = UIStackView()
    private var content: BarContent = .empty
    private var theme = Theme(dark: false)

    override init(frame: CGRect) {
        super.init(frame: frame)
        stack.axis = .horizontal
        stack.alignment = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func show(_ content: BarContent, theme: Theme) {
        guard content != self.content || theme != self.theme else { return }
        self.content = content
        self.theme = theme
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        stack.distribution = .fillEqually
        stack.spacing = 0

        switch content {
        case .empty:
            break
        case let .title(text):
            let label = UILabel()
            label.text = text
            label.font = .systemFont(ofSize: 14, weight: .medium)
            label.textColor = theme.secondaryText
            label.textAlignment = .center
            stack.addArrangedSubview(label)
        case let .emoji(list):
            list.forEach { stack.addArrangedSubview(emojiButton($0, pick: .emoji($0))) }
        case let .colon(list):
            stack.distribution = .fill
            stack.spacing = 4
            stack.addArrangedSubview(colonChip())
            let row = UIStackView(arrangedSubviews: list.map { emojiButton($0, pick: .colonEmoji($0)) })
            row.distribution = .fillEqually
            stack.addArrangedSubview(row)
        case let .typing(word, misspelled, candidates):
            addSlots([
                wordButton(typedTitle(word, misspelled: misspelled), pick: .keepTyped(word), highlighted: false),
                candidates.first.map { wordButton(plainTitle($0, bold: true), pick: .word($0), highlighted: true) },
                candidates.dropFirst().first.map { wordButton(plainTitle($0, bold: false), pick: .word($0), highlighted: false) },
            ])
        case let .undo(original):
            addSlots([wordButton(undoTitle(original), pick: .undo, highlighted: false), nil, nil])
        }
    }

    private func addSlots(_ slots: [UIView?]) {
        for (index, slot) in slots.enumerated() {
            let container = UIView()
            if let slot {
                slot.translatesAutoresizingMaskIntoConstraints = false
                container.addSubview(slot)
                NSLayoutConstraint.activate([
                    slot.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 3),
                    slot.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -3),
                    slot.topAnchor.constraint(equalTo: container.topAnchor),
                    slot.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                ])
            }
            if index > 0 {
                let divider = UIView()
                divider.backgroundColor = theme.divider
                divider.translatesAutoresizingMaskIntoConstraints = false
                container.addSubview(divider)
                NSLayoutConstraint.activate([
                    divider.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                    divider.widthAnchor.constraint(equalToConstant: 1 / UIScreen.main.scale),
                    divider.centerYAnchor.constraint(equalTo: container.centerYAnchor),
                    divider.heightAnchor.constraint(equalTo: container.heightAnchor, multiplier: 0.6),
                ])
            }
            stack.addArrangedSubview(container)
        }
    }

    private func wordButton(_ title: NSAttributedString, pick: Pick, highlighted: Bool) -> UIButton {
        let button = UIButton(type: .custom)
        button.setAttributedTitle(title, for: .normal)
        button.titleLabel?.lineBreakMode = .byTruncatingTail
        button.layer.cornerRadius = 8
        button.layer.cornerCurve = .continuous
        button.backgroundColor = highlighted ? theme.pill : .clear
        button.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.delegate?.suggestionBar(self, didPick: pick)
        }, for: .touchUpInside)
        return button
    }

    private func emojiButton(_ emoji: String, pick: Pick) -> UIButton {
        let button = UIButton(type: .custom)
        button.setTitle(emoji, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 26)
        button.accessibilityLabel = emoji
        button.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.delegate?.suggestionBar(self, didPick: pick)
        }, for: .touchUpInside)
        return button
    }

    private func colonChip() -> UIView {
        let label = UILabel()
        label.text = ":"
        label.font = .monospacedSystemFont(ofSize: 17, weight: .semibold)
        label.textAlignment = .center
        label.textColor = theme.secondaryText
        label.backgroundColor = theme.pill
        label.layer.cornerRadius = 6
        label.layer.cornerCurve = .continuous
        label.clipsToBounds = true
        label.accessibilityLabel = "Emoji search"
        label.widthAnchor.constraint(equalToConstant: 26).isActive = true
        return label
    }

    private func plainTitle(_ text: String, bold: Bool) -> NSAttributedString {
        NSAttributedString(string: text, attributes: [
            .font: UIFont.systemFont(ofSize: 16, weight: bold ? .semibold : .regular),
            .foregroundColor: theme.text,
        ])
    }

    private func typedTitle(_ word: String, misspelled: Bool) -> NSAttributedString {
        var attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 16),
            .foregroundColor: theme.text,
        ]
        if misspelled {
            attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue | NSUnderlineStyle.patternDot.rawValue
            attributes[.underlineColor] = theme.misspelled
        }
        return NSAttributedString(string: word, attributes: attributes)
    }

    private func undoTitle(_ original: String) -> NSAttributedString {
        let result = NSMutableAttributedString()
        let config = UIImage.SymbolConfiguration(pointSize: 13, weight: .medium)
        if let image = UIImage(systemName: "arrow.uturn.backward", withConfiguration: config)?
            .withTintColor(theme.secondaryText, renderingMode: .alwaysOriginal) {
            result.append(NSAttributedString(attachment: NSTextAttachment(image: image)))
            result.append(NSAttributedString(string: " "))
        }
        result.append(NSAttributedString(string: original, attributes: [
            .font: UIFont.systemFont(ofSize: 16),
            .foregroundColor: theme.secondaryText,
        ]))
        return result
    }
}

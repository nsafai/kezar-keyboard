import UIKit

protocol EmojiPanelDelegate: AnyObject {
    func emojiPanel(_ panel: EmojiPanelView, didPick emoji: String, base: String)
    func emojiPanel(_ panel: EmojiPanelView, didSwitchTo layer: Layer)
    func emojiPanelDidDelete(_ panel: EmojiPanelView)
    func emojiPanel(_ panel: EmojiPanelView, didShowSection title: String)
}

/// The emoji room. Same footprint as the keys, and its ABC and 123 keys sit exactly where the
/// emoji and 123 keys were, so the way back is where you came in.
final class EmojiPanelView: UIView, UICollectionViewDataSource, UICollectionViewDelegate {
    weak var delegate: EmojiPanelDelegate?
    var theme = Theme(dark: false) { didSet { applyTheme() } }
    var metrics = KeyMetrics.portrait { didSet { setNeedsLayout() } }
    var showsNextKeyboard = false { didSet { setNeedsLayout() } }

    private static let sectionSymbols = [
        "clock", "face.smiling", "hand.raised", "leaf", "fork.knife",
        "car", "soccerball", "lightbulb", "heart", "flag",
    ]

    private var titles: [String] = []
    private struct Item {
        var shown: String
        let base: String
        let tones: [String]?
    }

    private var sections: [[Item]] = []
    private let layout = UICollectionViewFlowLayout()
    private lazy var grid = UICollectionView(frame: .zero, collectionViewLayout: layout)
    private let numbersKey = KeyCapView()
    private let lettersKey = KeyCapView()
    private let deleteKey = KeyCapView()
    private let strip = UIStackView()
    private var stripButtons: [UIButton] = []
    private let tonePicker = KeyPopupView()
    private var toneOptions: [String] = []
    private var toneBase = ""
    private var currentSection = -1
    private var deleteTimer: Timer?

    override init(frame: CGRect) {
        super.init(frame: frame)
        layout.scrollDirection = .horizontal
        layout.minimumLineSpacing = 0
        layout.minimumInteritemSpacing = 0
        grid.backgroundColor = .clear
        grid.showsHorizontalScrollIndicator = false
        grid.dataSource = self
        grid.delegate = self
        grid.register(EmojiCell.self, forCellWithReuseIdentifier: "emoji")
        addSubview(grid)

        let hold = UILongPressGestureRecognizer(target: self, action: #selector(longPressed(_:)))
        hold.minimumPressDuration = 0.4
        grid.addGestureRecognizer(hold)

        for (key, action) in [(numbersKey, #selector(tapNumbers(_:))), (lettersKey, #selector(tapLetters(_:)))] {
            key.isUserInteractionEnabled = true
            key.addGestureRecognizer(UITapGestureRecognizer(target: self, action: action))
            addSubview(key)
        }
        deleteKey.isUserInteractionEnabled = true
        let deletePress = UILongPressGestureRecognizer(target: self, action: #selector(deletePressed(_:)))
        deletePress.minimumPressDuration = 0
        deleteKey.addGestureRecognizer(deletePress)
        addSubview(deleteKey)

        strip.axis = .horizontal
        strip.distribution = .fillEqually
        addSubview(strip)
        for (index, symbol) in Self.sectionSymbols.enumerated() {
            let button = UIButton(type: .custom)
            button.setImage(UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 15)), for: .normal)
            button.tag = index
            button.addTarget(self, action: #selector(tapSection(_:)), for: .touchUpInside)
            strip.addArrangedSubview(button)
            stripButtons.append(button)
        }
        tonePicker.isHidden = true
        addSubview(tonePicker)
        applyTheme()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func reload(catalog: EmojiCatalog?, frequent: [String], tones: [String: String]) {
        guard let catalog else { return }
        titles = ["Frequently used"] + catalog.groups
        let frequentItems = frequent.map { shown -> Item in
            let base = catalog.emoji(for: shown)
            return Item(shown: shown, base: base?.character ?? shown, tones: base?.skinTones)
        }
        sections = [frequentItems] + catalog.byGroup.map { group in
            group.map { Item(shown: tones[$0.character] ?? $0.character, base: $0.character, tones: $0.skinTones) }
        }
        grid.reloadData()
        currentSection = -1
        let start = frequentItems.isEmpty ? 1 : 0
        if sections.indices.contains(start), !sections[start].isEmpty {
            grid.layoutIfNeeded()
            grid.scrollToItem(at: IndexPath(item: 0, section: start), at: .left, animated: false)
            grid.contentOffset.x -= layout.sectionInset.left
        }
        updateCurrentSection()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let keys = KeyLayout.keys(for: .letters, size: bounds.size, metrics: metrics, showsNextKeyboard: showsNextKeyboard)
        guard let numbers = keys.first(where: { $0.action == .layer(.numbers) }),
              let emoji = keys.first(where: { $0.action == .emoji }),
              let ret = keys.first(where: { $0.action == .returnKey }) else { return }
        numbersKey.frame = numbers.frame
        lettersKey.frame = emoji.frame
        deleteKey.frame = ret.frame
        strip.frame = CGRect(x: emoji.frame.maxX + 4, y: emoji.frame.minY, width: ret.frame.minX - emoji.frame.maxX - 8, height: emoji.frame.height)

        let gridHeight = max(0, numbers.frame.minY - 6)
        grid.frame = CGRect(x: 0, y: 0, width: bounds.width, height: gridHeight)
        let rows: CGFloat = metrics.rowHeight > 45 ? 5 : 3
        let side = floor(gridHeight / rows)
        if layout.itemSize.height != side {
            layout.itemSize = CGSize(width: side, height: side)
            layout.sectionInset = UIEdgeInsets(top: 0, left: 10, bottom: 0, right: 10)
            layout.invalidateLayout()
        }
    }

    private func applyTheme() {
        numbersKey.configure(title: "123", symbol: nil, function: true, pressed: false, hidden: false, theme: theme)
        lettersKey.configure(title: "ABC", symbol: nil, function: true, pressed: false, hidden: false, theme: theme)
        deleteKey.configure(title: nil, symbol: "delete.left", function: true, pressed: false, hidden: false, theme: theme)
        highlightStrip()
    }

    private func highlightStrip() {
        for button in stripButtons {
            button.tintColor = button.tag == currentSection ? theme.text : theme.secondaryText
        }
    }

    // MARK: Data

    func numberOfSections(in collectionView: UICollectionView) -> Int { sections.count }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        sections[section].count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "emoji", for: indexPath) as! EmojiCell
        cell.label.text = sections[indexPath.section][indexPath.item].shown
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let item = sections[indexPath.section][indexPath.item]
        delegate?.emojiPanel(self, didPick: item.shown, base: item.base)
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        updateCurrentSection()
        hideTonePicker()
    }

    private func updateCurrentSection() {
        let probe = CGPoint(x: grid.contentOffset.x + 20, y: 10)
        let section = grid.indexPathForItem(at: probe)?.section
            ?? grid.indexPathsForVisibleItems.map(\.section).min()
        guard let section, section != currentSection, titles.indices.contains(section) else { return }
        currentSection = section
        highlightStrip()
        delegate?.emojiPanel(self, didShowSection: titles[section])
    }

    // MARK: Actions

    @objc private func tapSection(_ sender: UIButton) {
        guard sections.indices.contains(sender.tag), !sections[sender.tag].isEmpty else { return }
        grid.scrollToItem(at: IndexPath(item: 0, section: sender.tag), at: .left, animated: false)
        grid.contentOffset.x -= layout.sectionInset.left
        updateCurrentSection()
    }

    @objc private func tapNumbers(_ sender: UITapGestureRecognizer) {
        delegate?.emojiPanel(self, didSwitchTo: .numbers)
    }

    @objc private func tapLetters(_ sender: UITapGestureRecognizer) {
        delegate?.emojiPanel(self, didSwitchTo: .letters)
    }

    @objc private func deletePressed(_ sender: UILongPressGestureRecognizer) {
        switch sender.state {
        case .began:
            deleteKey.configure(title: nil, symbol: "delete.left", function: true, pressed: true, hidden: false, theme: theme)
            delegate?.emojiPanelDidDelete(self)
            deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: false) { [weak self] _ in
                self?.deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.09, repeats: true) { [weak self] _ in
                    guard let self else { return }
                    self.delegate?.emojiPanelDidDelete(self)
                }
            }
        case .ended, .cancelled, .failed:
            deleteTimer?.invalidate()
            deleteTimer = nil
            applyTheme()
        default:
            break
        }
    }

    @objc private func longPressed(_ sender: UILongPressGestureRecognizer) {
        let point = sender.location(in: self)
        switch sender.state {
        case .began:
            guard let indexPath = grid.indexPathForItem(at: sender.location(in: grid)),
                  let tones = sections[indexPath.section][indexPath.item].tones,
                  let cell = grid.cellForItem(at: indexPath) else { return }
            toneBase = sections[indexPath.section][indexPath.item].base
            toneOptions = [toneBase] + tones
            let cellFrame = cell.convert(cell.bounds, to: self)
            let width = cellFrame.width * CGFloat(toneOptions.count)
            let x = min(max(0, cellFrame.midX - width / 2), bounds.width - width)
            tonePicker.frame = CGRect(x: x, y: max(0, cellFrame.minY - cellFrame.height - 4), width: width, height: cellFrame.height)
            tonePicker.show(options: toneOptions, selected: 0, theme: theme)
        case .changed:
            guard !tonePicker.isHidden else { return }
            let width = tonePicker.bounds.width / CGFloat(max(toneOptions.count, 1))
            tonePicker.select(Int(floor((point.x - tonePicker.frame.minX) / width)))
        case .ended:
            guard !tonePicker.isHidden, toneOptions.indices.contains(tonePicker.selected) else { return }
            delegate?.emojiPanel(self, didPick: toneOptions[tonePicker.selected], base: toneBase)
            hideTonePicker()
        default:
            hideTonePicker()
        }
    }

    private func hideTonePicker() {
        tonePicker.isHidden = true
    }

    /// After a skin tone is picked, show it in place of the default from now on.
    func setTone(_ shown: String, for base: String) {
        for s in sections.indices {
            for i in sections[s].indices where sections[s][i].base == base && sections[s][i].tones != nil {
                sections[s][i].shown = shown
            }
        }
        grid.reloadData()
    }
}

private final class EmojiCell: UICollectionViewCell {
    let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.textAlignment = .center
        label.font = .systemFont(ofSize: 30)
        contentView.addSubview(label)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = contentView.bounds
    }
}

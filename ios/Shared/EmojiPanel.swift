// Rohingya Phonetic Keyboard: the emoji page. Every emoji in nine groups, a recent list, and skin tones on hold.
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
// Only emoji that this iPhone or iPad can draw are shown. The recent list stays on the device (never sent anywhere).
import UIKit
import CoreText

final class EmojiPanel: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    struct Group { let name: String; let items: [[String]] }   // each item: the emoji, then its skin tones (if any)

    /// One emoji per group, used as the group buttons (same as Android).
    static let icons = ["😀", "👋", "🐻", "🍔", "🚗", "⚽", "💡", "🔣", "🏁"]
    private static var cache: [Group]?
    private static var category = 0          // -1 = recent
    private static let recentKey = "recentEmoji"

    var onEmoji: ((String) -> Void)?
    var onDelete: (() -> Void)?
    var onABC: (() -> Void)?
    var attachGlobe: ((UIButton) -> Void)?

    private let grid: UICollectionView
    private let layout = UICollectionViewFlowLayout()
    private var barButtons: [UIButton] = []
    private var catButtons: [UIButton] = []
    private let dark: Bool, pad: Bool, ink: UIColor, keyH: CGFloat, abcLabel: String, abcFont: UIFont, showGlobe: Bool
    private var deleteTimer: Timer?
    // hold menu (skin tones)
    private var pop: UIView?, popLabels: [UILabel] = [], popChoices: [String] = [], popIndex = 0

    // MARK: data
    /// Reads the list once. An emoji is kept only when the system emoji font draws it as one picture.
    static func groups() -> [Group] {
        if let c = cache { return c }
        let font = CTFontCreateWithName("AppleColorEmoji" as CFString, 20, nil)
        let one = width("😀", font)
        func drawable(_ s: String) -> Bool {
            for u in s.unicodeScalars {
                let v = u.value
                if v == 0x200D || v == 0xFE0F || v == 0x20E3 || (0x1F3FB...0x1F3FF).contains(v) || (0xE0020...0xE007F).contains(v) { continue }
                var units = Array(String(u).utf16), glyphs = [CGGlyph](repeating: 0, count: units.count)
                if !CTFontGetGlyphsForCharacters(font, &units, &glyphs, units.count) { return false }
            }
            return width(s, font) < one * 1.5     // a sequence the font does not know is drawn as several pictures
        }
        var out: [Group] = [], name = "", items: [[String]] = []
        for line in EmojiData.text.split(separator: "\n") {
            if line.hasPrefix("G\t") {
                if !name.isEmpty { out.append(Group(name: name, items: items)) }
                name = String(line.dropFirst(2)); items = []
                continue
            }
            let parts = line.split(separator: " ").map(String.init)
            guard let first = parts.first, drawable(first) else { continue }
            items.append([first] + parts.dropFirst().filter(drawable))
        }
        if !name.isEmpty { out.append(Group(name: name, items: items)) }
        cache = out
        return out
    }
    private static func width(_ s: String, _ font: CTFont) -> CGFloat {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font]))
        return CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    }
    static var recent: [String] {
        get { (UserDefaults.standard.string(forKey: recentKey) ?? "").split(separator: "\n").map(String.init) }
        set { UserDefaults.standard.set(newValue.prefix(32).joined(separator: "\n"), forKey: recentKey) }
    }
    private var items: [[String]] {
        if EmojiPanel.category < 0 { return EmojiPanel.recent.map { [$0] } }
        let g = EmojiPanel.groups()
        return g.isEmpty ? [] : g[min(EmojiPanel.category, g.count - 1)].items
    }

    // MARK: views
    init(dark: Bool, pad: Bool, ink: UIColor, keyH: CGFloat, abcLabel: String, abcFont: UIFont, showGlobe: Bool) {
        self.dark = dark; self.pad = pad; self.ink = ink; self.keyH = keyH
        self.abcLabel = abcLabel; self.abcFont = abcFont; self.showGlobe = showGlobe
        layout.minimumLineSpacing = 0; layout.minimumInteritemSpacing = 0
        grid = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(frame: .zero)
        if EmojiPanel.category == 0 && !EmojiPanel.recent.isEmpty && EmojiPanel.cache == nil { EmojiPanel.category = -1 }
        grid.backgroundColor = .clear; grid.showsVerticalScrollIndicator = false
        grid.dataSource = self; grid.delegate = self
        grid.register(Cell.self, forCellWithReuseIdentifier: "e")
        addSubview(grid)
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(held(_:)))
        hold.minimumPressDuration = 0.38
        grid.addGestureRecognizer(hold)

        let abc = bar(title: abcLabel, font: abcFont)
        abc.addTarget(self, action: #selector(tapABC), for: .touchUpInside); fnStyle(abc)
        if showGlobe {
            let g = bar(icon: "globe"); attachGlobeLater = g; fnStyle(g)
        }
        let rc = bar(icon: "clock"); rc.tag = 100 - 1
        rc.addTarget(self, action: #selector(tapCategory(_:)), for: .touchUpInside); catButtons.append(rc)
        for (i, icon) in EmojiPanel.icons.enumerated() {
            let b = bar(title: icon, font: .systemFont(ofSize: pad ? 24 : 20)); b.tag = 100 + i
            b.addTarget(self, action: #selector(tapCategory(_:)), for: .touchUpInside); catButtons.append(b)
        }
        let del = bar(icon: "del"); fnStyle(del)
        del.addTarget(self, action: #selector(deleteDown), for: .touchDown)
        del.addTarget(self, action: #selector(deleteUp), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        paintCategories()
    }
    required init?(coder: NSCoder) { fatalError() }
    private var attachGlobeLater: UIButton?
    override func didMoveToSuperview() {
        super.didMoveToSuperview()
        if let g = attachGlobeLater, superview != nil { attachGlobe?(g); attachGlobeLater = nil }
    }

    private func bar(title: String? = nil, font: UIFont? = nil, symbol: String? = nil, icon: String? = nil) -> UIButton {
        let b = UIButton(type: .custom)
        if let t = title { b.setTitle(t, for: .normal); b.titleLabel?.font = font; b.setTitleColor(ink, for: .normal) }
        if let s = symbol { b.setImage(UIImage(systemName: s, withConfiguration: UIImage.SymbolConfiguration(pointSize: pad ? 20 : 17)), for: .normal); b.tintColor = ink }
        if let s = icon { b.setImage(AIcon.image(s, (s == "clock" ? ink : fnInkColor), pad: pad).withRenderingMode(.alwaysOriginal), for: .normal) }
        b.layer.cornerRadius = 8
        addSubview(b); barButtons.append(b)
        return b
    }
    /// ABC, globe and delete look like the grey function keys (as on Android: fn colour, fnInk, shadow).
    private var fnInkColor: UIColor { dark ? UIColor(red: 227/255, green: 227/255, blue: 232/255, alpha: 1) : UIColor(red: 68/255, green: 71/255, blue: 79/255, alpha: 1) }
    private func fnStyle(_ b: UIButton) {
        b.backgroundColor = dark ? UIColor(red: 70/255, green: 70/255, blue: 73/255, alpha: 1) : UIColor(red: 171/255, green: 176/255, blue: 188/255, alpha: 1)
        let fi = dark ? UIColor(red: 227/255, green: 227/255, blue: 232/255, alpha: 1) : UIColor(red: 68/255, green: 71/255, blue: 79/255, alpha: 1)
        b.tintColor = fi; b.setTitleColor(fi, for: .normal); b.layer.cornerRadius = 8.5
        b.layer.shadowColor = UIColor.black.cgColor; b.layer.shadowOpacity = dark ? 1 : 0.3; b.layer.shadowRadius = 0; b.layer.shadowOffset = CGSize(width: 0, height: 1)
    }
    private func paintCategories() {
        let sel = dark ? UIColor(white: 1, alpha: 0.2) : UIColor(white: 0, alpha: 0.12)
        for b in catButtons { b.backgroundColor = b.tag - 100 == EmojiPanel.category ? sel : .clear }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let W = bounds.width, side: CGFloat = pad ? 8 : 4
        let gridH = bounds.height - keyH - 2
        grid.frame = CGRect(x: side, y: 0, width: W - 2 * side, height: gridH)
        let cols = CGFloat(pad ? 12 : 8)
        let cw = floor(grid.bounds.width / cols)
        layout.itemSize = CGSize(width: cw, height: pad ? 56 : 44)
        // ABC is one and a half buttons wide; every other bar button is one wide.
        let n = CGFloat(barButtons.count) + 0.5, bw = (W - 2 * side) / n
        var x = side
        for (i, b) in barButtons.enumerated() {
            let w = i == 0 ? bw * 1.5 : bw
            b.frame = CGRect(x: x, y: gridH + 2, width: w, height: keyH).insetBy(dx: 1, dy: 2)
            x += w
        }
    }

    // MARK: grid
    func collectionView(_ cv: UICollectionView, numberOfItemsInSection section: Int) -> Int { items.count }
    func collectionView(_ cv: UICollectionView, cellForItemAt ip: IndexPath) -> UICollectionViewCell {
        let c = cv.dequeueReusableCell(withReuseIdentifier: "e", for: ip) as! Cell
        let list = items
        c.label.text = ip.item < list.count ? list[ip.item][0] : nil
        c.label.font = .systemFont(ofSize: pad ? 38 : 31)
        return c
    }
    func collectionView(_ cv: UICollectionView, didSelectItemAt ip: IndexPath) {
        let list = items
        if ip.item < list.count { use(list[ip.item][0]) }
        cv.deselectItem(at: ip, animated: false)
    }
    private func use(_ e: String) {
        var r = EmojiPanel.recent; r.removeAll { $0 == e }; r.insert(e, at: 0); EmojiPanel.recent = r
        onEmoji?(e)
    }

    @objc private func tapCategory(_ b: UIButton) {
        EmojiPanel.category = b.tag - 100
        paintCategories(); grid.reloadData(); grid.setContentOffset(.zero, animated: false)
    }
    @objc private func tapABC() { onABC?() }
    @objc private func deleteDown() {
        onDelete?()
        deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
            self?.deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in self?.onDelete?() }
        }
    }
    @objc private func deleteUp() { deleteTimer?.invalidate(); deleteTimer = nil }

    // MARK: skin tones (hold)
    @objc private func held(_ g: UILongPressGestureRecognizer) {
        let p = g.location(in: self)
        switch g.state {
        case .began:
            guard let ip = grid.indexPathForItem(at: g.location(in: grid)), ip.item < items.count,
                  let cell = grid.cellForItem(at: ip) else { return }
            let choices = items[ip.item]
            if choices.count < 2 { use(choices[0]); return }
            showPop(choices, above: cell.convert(cell.bounds, to: self))
        case .changed:
            guard let v = pop else { return }
            let x = p.x - v.frame.minX
            for (j, l) in popLabels.enumerated() where x >= l.frame.minX - 2 && x <= l.frame.maxX + 2 { popIndex = j }
            paintPop()
        case .ended:
            if pop != nil, popChoices.indices.contains(popIndex) { use(popChoices[popIndex]) }
            closePop()
        default:
            closePop()
        }
    }
    private func showPop(_ choices: [String], above f: CGRect) {
        closePop()
        let cw: CGFloat = pad ? 52 : 42, h: CGFloat = pad ? 58 : 50
        let w = cw * CGFloat(choices.count) + 8
        let x = min(max(4, f.midX - w / 2), bounds.width - w - 4)
        let v = UIView(frame: CGRect(x: x, y: max(0, f.minY - h - 4), width: w, height: h))
        v.backgroundColor = dark ? UIColor(red: 99/255, green: 99/255, blue: 102/255, alpha: 1) : .white
        v.layer.cornerRadius = 18; v.layer.shadowColor = UIColor.black.cgColor; v.layer.shadowOpacity = dark ? 0.33 : 0.15; v.layer.shadowRadius = 0; v.layer.shadowOffset = CGSize(width: 0, height: 2)
        for (j, c) in choices.enumerated() {
            let l = UILabel(frame: CGRect(x: 4 + CGFloat(j) * cw, y: 4, width: cw, height: h - 8))
            l.text = c; l.textAlignment = .center; l.font = .systemFont(ofSize: pad ? 34 : 28)
            l.layer.cornerRadius = 10; l.clipsToBounds = true
            v.addSubview(l); popLabels.append(l)
        }
        addSubview(v); pop = v; popChoices = choices; popIndex = 0; paintPop()
    }
    private func paintPop() { for (j, l) in popLabels.enumerated() { l.backgroundColor = j == popIndex ? (dark ? UIColor(red: 142/255, green: 142/255, blue: 147/255, alpha: 1) : UIColor(red: 229/255, green: 230/255, blue: 234/255, alpha: 1)) : .clear } }
    private func closePop() { pop?.removeFromSuperview(); pop = nil; popLabels = []; popChoices = [] }
    func reset() { closePop(); deleteUp() }

    private final class Cell: UICollectionViewCell {
        let label = UILabel()
        override init(frame: CGRect) {
            super.init(frame: frame)
            label.textAlignment = .center; label.adjustsFontSizeToFitWidth = true; label.minimumScaleFactor = 0.6
            contentView.addSubview(label)
            selectedBackgroundView = UIView(); selectedBackgroundView?.layer.cornerRadius = 8
            selectedBackgroundView?.backgroundColor = UIColor(white: 0.5, alpha: 0.25)
        }
        required init?(coder: NSCoder) { fatalError() }
        override func layoutSubviews() { super.layoutSubviews(); label.frame = contentView.bounds }
    }
}

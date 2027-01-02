// Rohingya Phonetic Keyboard: native key view (UIKit). Shared by the keyboard extension and the test harness.
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
import UIKit
import CoreText

/// The text box the keys write into: the system text document proxy, or a text view in the test harness.
protocol TextHost: AnyObject {
    var textBefore: String? { get }
    var textAfter: String? { get }
    var isPlainField: Bool { get }
    var returnLabel: String? { get }      // nil = ordinary new line
    var needsGlobeKey: Bool { get }
    func insert(_ s: String)
    func deleteBackward()
    func moveCursor(utf16 offset: Int)
    func attachGlobe(_ button: UIButton)
    var isSecureField: Bool { get }
    /// "pass" for boxes that take English keys only (passwords); "" for any other box.
    var keyboardKind: String { get }
}
extension TextHost {
    var isSecureField: Bool { false }
    var keyboardKind: String { "" }
}

/// The invisible RIGHT-TO-LEFT MARK. The keyboard never types it; if text already holds one,
/// Delete takes it together with the character before it and the space-bar cursor steps over it.
enum Bidi {
    static let RLM: U = 0x200F
}

enum KeyKind: Equatable { case char(String), shift, del, num, abc, sym, emoji, space, ret, globe, enShift, enNum, blank }

struct KeyDef { var kind: KeyKind; var label: String; var flex: CGFloat; var style: Int; var lead: CGFloat = 0 } // style 0 letter, 1 function, 2 mark; flex and lead in units of a 10-unit row

final class KeyboardView: UIView {
    weak var host: TextHost?
    private enum Page { case letters, shift, num, sym, emoji, en, enNum, enSym }
    private var page: Page = .letters
    private var caps = false
    /// The Rohingya pages, including numbers, symbols and emoji (not the English pages).
    private var rohingyaPage: Bool { page != .en && page != .enNum && page != .enSym }
    private var englishField: Bool { !(host?.keyboardKind ?? "").isEmpty }
    /// The page a text box starts on: English keys in password boxes only.
    private var startPage: Page { englishField ? .en : .letters }
    /// Bracket keys on the Rohingya pages type the character that looks like the key in right-to-left text,
    /// as the Arabic keyboards do (as on Android). The labels stay the same.
    static func mirror(_ s: String) -> String {
        switch s {
        case "(": return ")"; case ")": return "("
        case "[": return "]"; case "]": return "["
        case "{": return "}"; case "}": return "{"
        case "<": return ">"; case ">": return "<"
        default: return s
        }
    }
    private var shiftLock = false, lastShiftTap: TimeInterval = 0
    private var rows: [[KeyDef]] = []
    private var keyViews: [(UIView, KeyDef)] = []
    private let bar = UIView()
    private let seps = [UIView(), UIView()]   // thin lines between the three suggestions (as on Android)
    private var sugButtons: [UIButton] = []
    private var emojiPanel: EmojiPanel?
    private static var words: Suggester?
    static var fontName = "RLISans-Regular"   // RLI Sans 1.000 (Noto Sans Hanifi Rohingya 2.102 with corrected Ma at word end and vowel carrier joining), SIL Open Font License 1.1

    // touch state
    private var active: (touch: UITouch, index: Int)?
    private var holdTimer: Timer?, repeatTimer: Timer?
    private var preview: UIView?   // key preview balloon (iPhone standard), never in password fields or on the emoji page
    private var popup: UIView?, popChoices: [String] = [], popIndex = 0, popLabels: [UILabel] = []
    private var cursorMode = false, cursorX: CGFloat = 0, spaceDownX: CGFloat = 0, spaceHeld = false

    static func registerFont() {
        guard let url = Bundle.main.url(forResource: "RLISans-Regular", withExtension: "ttf") else { return }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }
    static func loadWords() { if words == nil { words = Suggester() } }

    init(host: TextHost) {
        self.host = host
        super.init(frame: .zero)
        KeyboardView.registerFont(); KeyboardView.loadWords()
        isMultipleTouchEnabled = true
        backgroundColor = trayColor   // same tray grey as Android
        addSubview(bar)
        for _ in 0..<3 {
            let b = UIButton(type: .custom)
            b.titleLabel?.font = rs(19); b.titleLabel?.lineBreakMode = .byTruncatingTail
            b.addTarget(self, action: #selector(pickSuggestion(_:)), for: .touchUpInside)
            bar.addSubview(b); sugButtons.append(b)
        }
        for v in seps { v.isUserInteractionEnabled = false; v.isHidden = true; bar.addSubview(v) }
        page = startPage
        build()
    }
    required init?(coder: NSCoder) { fatalError() }

    // MARK: metrics and colours
    private var dark: Bool { traitCollection.userInterfaceStyle == .dark }
    // Colours = Android KeyboardView.java (bg, keyBg, fnInk), so both phones look the same.
    var trayColor: UIColor { dark ? UIColor(red: 43/255, green: 43/255, blue: 45/255, alpha: 1) : UIColor(red: 226/255, green: 227/255, blue: 231/255, alpha: 1) }
    private var keyColor: UIColor { dark ? UIColor(red: 107/255, green: 107/255, blue: 110/255, alpha: 1) : .white }
    private var fnColor: UIColor { dark ? UIColor(red: 70/255, green: 70/255, blue: 73/255, alpha: 1) : UIColor(red: 171/255, green: 176/255, blue: 188/255, alpha: 1) }
    private var markColor: UIColor { keyColor }
    private var pressColor: UIColor { dark ? UIColor(red: 142/255, green: 142/255, blue: 147/255, alpha: 1) : UIColor(red: 196/255, green: 198/255, blue: 204/255, alpha: 1) }
    private var ink: UIColor { dark ? .white : .black }
    private var fnInk: UIColor { dark ? UIColor(red: 227/255, green: 227/255, blue: 232/255, alpha: 1) : UIColor(red: 68/255, green: 71/255, blue: 79/255, alpha: 1) }
    private var spaceInk: UIColor { dark ? UIColor(red: 209/255, green: 209/255, blue: 214/255, alpha: 1) : UIColor(red: 142/255, green: 142/255, blue: 147/255, alpha: 1) }
    private var shadowOpacity: Float { dark ? 1 : 0.3 }
    /// Blue return key only for search, go, send and done, as on Android (goAction).
    private var blueReturn: Bool { ["search", "go", "send", "done"].contains(host?.returnLabel ?? "") }
    private var isPad: Bool { traitCollection.userInterfaceIdiom == .pad }
    private var landscape: Bool { !isPad && bounds.width > 500 }
    private var keyH: CGFloat { isPad ? (landscape ? 52 : 58) : (landscape ? 38 : 46) }
    private var gapV: CGFloat { landscape ? 7 : 10 }
    private var barH: CGFloat { landscape ? 32 : 36 }   // as on Android
    var preferredHeight: CGFloat {   // bottom margin 18 portrait, 10 landscape (as on Android)
        let bottom: CGFloat = landscape ? 10 : 18
        let keys: CGFloat = 4 * keyH + 3 * gapV
        return barH + 8 + keys + bottom
    }
    func rs(_ size: CGFloat) -> UIFont { UIFont(name: KeyboardView.fontName, size: size) ?? .systemFont(ofSize: size) }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) { super.traitCollectionDidChange(previous); build() }

    // MARK: layout definition
    private static func chars(_ a: [U]) -> [String] { a.map { Engine.string([$0]) } }
    /// Layout 1.0 (desktop/layout/layoutD.json): the computer letter places, rows of 10, 9 and 7.
    /// Plain: Q Nya, W Wa, E E, R Ra, T Tha, Y Ya, U, I, O vowels, P Pa / A A, S Sa, D Dha, F Fa, G Ga, H Ha, J Ja, K Ka, L La /
    /// Z Za, X Sha, C Cha, V carrier, B Ba, N Na, M Ma.
    static let letters: [[U]] = [
        [0x10D1B, 0x10D16, 0x10D20, 0x10D0C, 0x10D03, 0x10D18, 0x10D1F, 0x10D1E, 0x10D21, 0x10D02],
        [0x10D1D, 0x10D0F, 0x10D0A, 0x10D09, 0x10D12, 0x10D07, 0x10D05, 0x10D11, 0x10D13],
        [0x10D0E, 0x10D10, 0x10D06, 0x10D00, 0x10D01, 0x10D15, 0x10D14]]
    /// Shift (one key, then back to the letters; two quick taps lock it). 0 = no second character: the key is blank and types nothing.
    /// Q Sakin, W Kinna Wa, E Tela, R Rda, T Ta, Y Kinna Ya / A Taana, D Da, G Nga, H Har Bhai, K Kha / V Thossi, N Nakhon Na.
    static let shifted: [[U]] = [
        [0x10D22, 0x10D17, 0x10D25, 0x10D0D, 0x10D04, 0x10D19, 0, 0, 0, 0],
        [0x10D26, 0, 0x10D0B, 0, 0x10D1A, 0x10D24, 0, 0x10D08, 0],
        [0, 0, 0, 0x10D27, 0, 0x10D23, 0]]
    private static let mid = ["-", "/", ":", "\u{061B}", "(", ")", "$", "&", "@", "\""]
    private static let punct = ["\u{06D4}", "\u{060C}", "\u{061F}", "!", "'"]
    private static let digits: [U] = [0x10D31, 0x10D32, 0x10D33, 0x10D34, 0x10D35, 0x10D36, 0x10D37, 0x10D38, 0x10D39, 0x10D30]
    private static let enRows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"].map { $0.map { String($0) } }
    private static let enNumRows = [Array("1234567890").map { String($0) }, ["-", "/", ":", ";", "(", ")", "$", "&", "@", "\""], [".", ",", "?", "!", "'"]]
    private static let symbols = ["[", "]", "{", "}", "#", "%", "^", "*", "+", "=", "_", "\\", "|", "~", "<", ">", "\u{20AC}", "\u{00A3}", "\u{00A5}", "\u{2022}"]

    static func label(_ s: String) -> String {
        // Thossi, Tela, Har Bhai and Taana sit on a dotted circle; Sakin and Nakhon Na are shown plain.
        if let f = s.unicodeScalars.first, !(0x10D22...0x10D23).contains(f.value), f.properties.generalCategory == .nonspacingMark { return "\u{25CC}" + s }
        return s
    }
    /// Choices shown when a key is held. The vowel carrier has none, because nothing may sit on it.
    static func hold(_ s: String) -> [String] {
        let a = Engine.scalars(s)
        guard a.count == 1, let c = a.first else { return [] }
        let S = { (v: [U]) in Engine.string(v) }
        switch c {
        case RK.carrier: return []
        case 0x10D16: return [S([0x10D17]), S([c, RK.thossi])]
        case 0x10D18: return [S([0x10D19]), S([0x10D19, RK.tela]), S([0x10D19, RK.harBhai]), S([0x10D19, RK.taana]), S([c, RK.thossi])]
        case 0x10D15: return [S([RK.nakhonNa]), S([c, RK.thossi])]
        // The second letter of a key, the same as Shift on that key (rsk-core layout.rs).
        case 0x10D0C: return [S([0x10D0D]), S([c, RK.thossi])]
        case 0x10D03: return [S([0x10D04]), S([c, RK.thossi])]
        case 0x10D0A: return [S([0x10D0B]), S([c, RK.thossi])]
        case 0x10D12: return [S([0x10D1A]), S([c, RK.thossi])]
        case 0x10D11: return [S([0x10D08]), S([c, RK.thossi])]
        case _ where RK.isVowel(c): return [S([c, RK.tela]), S([c, RK.harBhai]), S([c, RK.taana])]
        case _ where RK.isConsonant(c): return [S([c, RK.thossi])]
        case RK.fullStop: return ["."]
        case RK.comma: return [","]
        case RK.question: return ["?"]
        case RK.semicolon: return [";"]
        case 0x2D: return ["\u{2014}"]   // no Tatweel
        case 0x10D30...0x10D39: return [String(c - 0x10D30)]
        default: return []
        }
    }

    /// The pages, on one grid of 10 units per row like Apple's iPhone keyboard:
    /// a key `flex` units wide starts `lead` units after the key before it.
    private func definition() -> [[KeyDef]] {
        let ch = { (s: String, st: Int, fl: CGFloat) in KeyDef(kind: .char(s), label: KeyboardView.label(s), flex: fl, style: st) }
        let F = { (k: KeyKind, l: String, fl: CGFloat) in KeyDef(kind: k, label: l, flex: fl, style: 1) }
        let lead = { (k: KeyDef, u: CGFloat) -> KeyDef in var k = k; k.lead = u; return k }
        let del = lead(F(.del, "ic:del", 1.25), 0.25)
        let d3 = Engine.string(Array(KeyboardView.digits[0..<3])), a3 = "\u{10D00}\u{10D01}\u{10D02}"
        /// A row of 9 letters is set in by half a key on each side; the third row has Shift and Delete at the ends.
        func letterRows(_ R: [[String]], _ shiftKey: KeyDef) -> [[KeyDef]] {
            let key = { (s: String) -> KeyDef in s.isEmpty ? KeyDef(kind: .blank, label: "", flex: 1, style: 0) : ch(s, 0, 1) }
            var r1 = R[1].map(key); r1[0].lead = 0.5
            var r2 = R[2].map(key); r2[0].lead = 0.25
            return [R[0].map(key), r1, [shiftKey] + r2 + [del]]
        }
        func signRows(_ a: [String], _ b: [String], _ c: [String], _ first: KeyDef) -> [[KeyDef]] {
            var r2 = c.map { ch($0, 0, 1.4) }; r2[0].lead = 0.25
            return [a.map { ch($0, 0, 1) }, b.map { ch($0, 0, 1) }, [first] + r2 + [del]]
        }
        let S = { (row: [U]) in row.map { $0 == 0 ? "" : Engine.string([$0]) } }
        var r: [[KeyDef]] = []
        switch page {
        case .letters, .emoji:
            r = letterRows(KeyboardView.letters.map(S), F(.shift, "ic:shift", 1.25))
        case .shift:
            // The Shift key is white while Shift is on (Apple's look); blank keys type nothing.
            r = letterRows(KeyboardView.shifted.map(S), KeyDef(kind: .abc, label: shiftLock ? "ic:lock" : "ic:shifton", flex: 1.25, style: 0))
        case .num:
            r = signRows(KeyboardView.chars(KeyboardView.digits), KeyboardView.mid, KeyboardView.punct, F(.sym, "#+=", 1.25))
        case .sym:
            r = signRows(Array(KeyboardView.symbols[0..<10]), Array(KeyboardView.symbols[10..<20]), KeyboardView.punct, F(.num, d3, 1.25))
        case .en:
            let E = KeyboardView.enRows.map { row in row.map { caps ? $0.uppercased() : $0 } }
            let sk = caps ? KeyDef(kind: .enShift, label: "ic:shifton", flex: 1.25, style: 0) : F(.enShift, "ic:shift", 1.25)
            r = letterRows(E, sk)
        case .enNum:
            let N = KeyboardView.enNumRows
            r = signRows(N[0], N[1], N[2], F(.sym, "#+=", 1.25))
        case .enSym:
            r = signRows(Array(KeyboardView.symbols[0..<10]), Array(KeyboardView.symbols[10..<20]), KeyboardView.enNumRows[2], F(.enNum, "123", 1.25))
        }
        // Bottom row = Apple's iPhone keyboard: 123, emoji, space, return (no comma or full stop beside the space bar;
        // they are on the 123 page). Apple's own globe sits under the keyboard on Face ID iPhones; where the system
        // asks the keyboard for a globe key (iPhones with a Home button, iPad), it goes after emoji, as on Apple's keyboard.
        let en = !rohingyaPage
        let numPage = page == .num || page == .sym || page == .enNum || page == .enSym
        let globe = host?.needsGlobeKey == true
        var bottom = [numPage ? F(.abc, en ? "ABC" : a3, 1.25) : F(en ? .enNum : .num, en ? "123" : d3, 1.25)]
        bottom.append(F(.emoji, "ic:face", 1.25))
        if globe { bottom.append(F(.globe, "sf:globe", 1.25)) }
        bottom.append(KeyDef(kind: .space, label: en ? "English" : "\u{10D0C}\u{10D1F}\u{10D07}\u{10D1D}\u{10D19}\u{10D1A}\u{10D12}\u{10D19}\u{10D1D}", flex: globe ? 3.75 : 5, style: 0))
        bottom.append(F(.ret, "ic:ret:" + (host?.returnLabel ?? "ret"), 2.5))
        r.append(bottom)
        return r
    }

    // MARK: building the views
    func build() {
        backgroundColor = trayColor   // follows light/dark changes
        keyViews.forEach { $0.0.removeFromSuperview() }
        keyViews = []
        emojiPanel?.reset(); emojiPanel?.removeFromSuperview(); emojiPanel = nil
        rows = definition()
        if page == .emoji {
            // The emoji page has its own bar: ABC, (globe), recent, nine groups, delete.
            rows = []
            let ep = EmojiPanel(dark: dark, pad: isPad, ink: ink, keyH: keyH, abcLabel: "\u{10D00}\u{10D01}\u{10D02}", abcFont: rs(19),
                                showGlobe: host?.needsGlobeKey == true)
            ep.onEmoji = { [weak self] e in self?.typeEmoji(e) }
            ep.onDelete = { [weak self] in self?.pressDelete() }
            ep.onABC = { [weak self] in guard let self = self else { return }; self.page = self.startPage; self.build() }
            ep.attachGlobe = { [weak self] b in self?.host?.attachGlobe(b) }
            addSubview(ep); emojiPanel = ep
        }
        for row in rows { for k in row { keyViews.append((makeKey(k), k)) } }
        setNeedsLayout()
        refreshBar()
    }

    private func makeKey(_ k: KeyDef) -> UIView {
        if k.kind == .globe {
            let b = UIButton(type: .custom)
            // Same grey and shadow as the other function keys (shift, delete, numbers).
            b.backgroundColor = fnColor; b.layer.cornerRadius = 8.5
            b.layer.shadowColor = UIColor.black.cgColor; b.layer.shadowOpacity = shadowOpacity; b.layer.shadowRadius = 0; b.layer.shadowOffset = CGSize(width: 0, height: 1)
            b.setImage(AIcon.image("globe", fnInk, pad: isPad), for: .normal)
            // The system's globe key: next keyboard on a tap, the keyboard list on a hold.
            host?.attachGlobe(b)
            addSubview(b); return b
        }
        let v = UIView()
        v.isUserInteractionEnabled = false
        v.backgroundColor = k.style == 1 ? fnColor : (k.style == 2 ? markColor : keyColor)
        if case .ret = k.kind, blueReturn { v.backgroundColor = .systemBlue }
        v.layer.cornerRadius = 8.5
        v.layer.shadowColor = UIColor.black.cgColor; v.layer.shadowOpacity = shadowOpacity; v.layer.shadowRadius = 0; v.layer.shadowOffset = CGSize(width: 0, height: 1)
        if k.label.hasPrefix("ic:") {
            // Icons drawn from the same shapes as Android (KeyboardView.java drawShift/drawDel/drawFace/drawGlobe/drawRet).
            let col: UIColor = k.kind == .ret ? (blueReturn ? .white : ink) : (k.style == 0 ? ink : fnInk)
            let iv = UIImageView(image: AIcon.image(String(k.label.dropFirst(3)), col, pad: isPad))
            iv.contentMode = .center; iv.tag = 7; v.addSubview(iv)
        } else if k.label.hasPrefix("sf:") {
            let iv = UIImageView(image: UIImage(systemName: String(k.label.dropFirst(3)), withConfiguration: UIImage.SymbolConfiguration(pointSize: 19, weight: .regular)))
            iv.tintColor = k.kind == .ret ? ink : fnInk; iv.contentMode = .center; iv.tag = 7; v.addSubview(iv)
        } else {
            let l = UILabel(); l.tag = 7; l.textAlignment = .center; l.text = k.label; l.adjustsFontSizeToFitWidth = true; l.minimumScaleFactor = 0.5
            switch k.kind {
            case .space:
                // The label always fits inside the space bar (narrower on the letters page, next to the comma and full stop).
                l.font = k.label == "English" ? .systemFont(ofSize: isPad ? 18 : 15) : rs(isPad ? 20 : 17); l.textColor = spaceInk
                l.minimumScaleFactor = 0.3
            case .ret: l.font = .systemFont(ofSize: 16); l.textColor = .white; l.text = k.label
            case .sym, .enNum: l.font = .systemFont(ofSize: 16); l.textColor = fnInk
            case .num: l.font = rs(19); l.textColor = fnInk
            case .abc: l.font = rohingyaPage ? rs(20) : .systemFont(ofSize: 16); l.textColor = fnInk
            default:
                // ، is drawn in the system font: the Rohingya typeface draws it high, so on the key it looked like
                // an English comma. It still types U+060C. Every other sign keeps the RLI Sans glyph.
                let latin = k.label == "\u{060C}" || (k.label.unicodeScalars.allSatisfy { $0.value < 0x0600 || $0.value > 0x06FF } && !k.label.unicodeScalars.contains { RK.isScript($0.value) })
                l.font = latin ? .systemFont(ofSize: isPad ? 26 : 22) : rs(isPad ? 30 : 25); l.textColor = ink
            }
            v.addSubview(l)
            // Hold hint (as on Android): the hold choice, small and grey, in the top-right corner of the letter key.
            if page == .letters, case .char(let t) = k.kind, let img = hintImage(t) {
                let iv = UIImageView(image: img); iv.tag = 8; iv.accessibilityIdentifier = Engine.scalars(t).first.map { KeyboardView.hintFor($0).first == 0xA0 ? "m" : "l" }; v.addSubview(iv)
            }
        }
        addSubview(v)
        return v
    }
    /// No hints on the keys, as on Apple, Samsung and Microsoft keyboards.
    static func hintFor(_ c: U) -> [U] { [] }
    private var hintCache: [String: UIImage] = [:]
    /// The hint drawn to its exact ink bounds, so it can be placed a fixed distance from the key corner.
    private func hintImage(_ t: String) -> UIImage? {
        let a = Engine.scalars(t)
        guard a.count == 1, !KeyboardView.hold(t).isEmpty else { return nil }
        let h = KeyboardView.hintFor(a[0]); guard !h.isEmpty else { return nil }
        let key = t + (dark ? "d" : "l")
        if let i = hintCache[key] { return i }
        let mark = h.first == 0xA0
        // Every hint the same visible size, as on Android. Measure the ink at 40 pt, then scale so that
        // max(width, height x 1.15) = 11 pt for a letter and 8 pt for Thossi.
        let color = dark ? UIColor(red: 0xC8/255, green: 0xC8/255, blue: 0xCE/255, alpha: 1) : UIColor(red: 0x6E/255, green: 0x6E/255, blue: 0x74/255, alpha: 1)
        func mk(_ size: CGFloat) -> CTLine {
            CTLineCreateWithAttributedString(NSAttributedString(string: Engine.string(h), attributes: [.font: rs(size), .foregroundColor: color]) as CFAttributedString)
        }
        let probe = CTLineGetImageBounds(mk(40), nil)
        guard probe.width > 0, probe.height > 0 else { return nil }
        let line = mk(40 * (mark ? 8 : 11) / max(probe.width, probe.height * 1.15))
        let ink = CTLineGetImageBounds(line, nil)
        guard ink.width > 0, ink.height > 0 else { return nil }
        let f = UIGraphicsImageRendererFormat.default(); f.opaque = false
        let img = UIGraphicsImageRenderer(size: CGSize(width: ceil(ink.width) + 1, height: ceil(ink.height) + 1), format: f).image { ctx in
            let c = ctx.cgContext
            c.textMatrix = .identity; c.translateBy(x: 0, y: ceil(ink.height) + 1); c.scaleBy(x: 1, y: -1)
            c.textPosition = CGPoint(x: -ink.minX + 0.5, y: -ink.minY + 0.5)
            CTLineDraw(line, c)
        }
        hintCache[key] = img
        return img
    }
    private func placeHint(_ v: UIView) {
        guard let iv = v.viewWithTag(8) as? UIImageView, let img = iv.image else { return }
        // The image has about 1 pt of padding around the ink: the ink sits 4 pt from the top and right edges (as on Android).
        iv.frame = CGRect(x: v.bounds.width - 4 - img.size.width + 1, y: 4 - 1, width: img.size.width, height: img.size.height)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let W = bounds.width, side: CGFloat = isPad ? 8 : 3, gapH: CGFloat = isPad ? 8 : 5
        bar.frame = CGRect(x: 0, y: 0, width: W, height: barH)
        let sw = W / 3
        // First suggestion on the right, as on Android (right-to-left script).
        for (i, b) in sugButtons.enumerated() { b.frame = CGRect(x: W - CGFloat(i + 1) * sw, y: 0, width: sw, height: barH) }
        for (i, v) in seps.enumerated() { v.frame = CGRect(x: CGFloat(i + 1) * sw - 0.5, y: 10, width: 1, height: barH - 18) }
        var y = barH + 8
        var idx = 0
        emojiPanel?.frame = CGRect(x: 0, y: y, width: W, height: 4 * keyH + 3 * gapV)
        for row in rows {
            // One grid of 10 units per row: a key of w units is w tenths of the row (gaps included)
            // minus one gap, so the edges of all rows line up as on Apple's keyboard.
            let unit: CGFloat = (W - 2 * side + gapH) / 10
            var u: CGFloat = 0
            for k in row {
                u += k.lead
                let x: CGFloat = side + unit * u
                let w: CGFloat = unit * k.flex - gapH
                u += k.flex
                let v = keyViews[idx].0
                v.frame = CGRect(x: x, y: y, width: w, height: keyH)
                v.viewWithTag(7)?.frame = v.bounds.insetBy(dx: 1, dy: 0)
                idx += 1
            }
            y += keyH + gapV
        }
    }

    // MARK: suggestions (no rule messages are shown: a refused key simply does nothing)
    private var before: [U] {
        var a = Engine.scalars(host?.textBefore ?? "")
        while a.first == 0xFFFD { a.removeFirst() }
        return a
    }
    func refreshBar() {
        var list: [[U]] = []
        calcResult = nil
        if page != .emoji && !cursorMode {
            // A sum such as 4+5= offers its result first (tap inserts it, with no space).
            if let r = Engine.calc(before) { calcResult = r; list = [Engine.scalars("= ") + r] }
            else if host?.isPlainField != true { list = KeyboardView.words?.suggest(before, max: 3) ?? [] }
        }
        for (i, b) in sugButtons.enumerated() {
            let t = i < list.count ? Engine.string(list[i]) : nil
            // SPEED: touch the button only when something changed (each change makes UIKit lay the bar out again).
            if b.title(for: .normal) != t { b.setTitle(t, for: .normal) }
            if b.titleColor(for: .normal) != ink { b.setTitleColor(ink, for: .normal) }
            if b.isHidden { b.isHidden = false }
            let f = calcResult != nil && i == 0 ? UIFont.systemFont(ofSize: 19) : rs(19)
            if b.titleLabel?.font != f { b.titleLabel?.font = f }
        }
        let sepC = dark ? UIColor(red: 85/255, green: 85/255, blue: 85/255, alpha: 1) : UIColor(red: 169/255, green: 173/255, blue: 181/255, alpha: 1)
        for v in seps { if v.isHidden != list.isEmpty { v.isHidden = list.isEmpty }; if v.backgroundColor != sepC { v.backgroundColor = sepC } }
    }
    private var signature = ""
    /// The kind of box the page was last chosen for. Set by both startInput and textDidChange, so that leaving a web,
    /// e-mail or password box brings the Rohingya keys back whenever iOS reports the new box (on Safari web pages
    /// iOS may keep reporting the e-mail box until the keyboard is shown again).
    private var boxKind: String?
    /// Called when the text box changes: rebuilds only when the return key or the box type is different.
    func textDidChange() {
        let kind = host?.keyboardKind ?? ""
        let sig = "\(host?.returnLabel ?? "")|\(host?.isPlainField ?? false)|\(host?.needsGlobeKey ?? false)|\(kind)"
        if (sig != signature || kind != boxKind) && active == nil {
            // Another kind of box: start on its page (Android configure); the same box keeps the page in use.
            if kind != boxKind { boxKind = kind; page = startPage; caps = false; shiftLock = false }
            signature = sig; build()
        } else { refreshBar() }
    }
    private var calcResult: [U]?
    @objc private func pickSuggestion(_ b: UIButton) {
        guard let t = b.title(for: .normal) else { return }
        if let r = calcResult, b === sugButtons.first { host?.insert(Engine.string(r)); refreshBar(); return }
        let w = Suggester.currentWord(before)
        deleteScalars(w.count)
        host?.insert(t)
        type([0x20])
    }

    // MARK: editing
    /// Removes `n` characters (Unicode scalars) before the cursor. The system may remove a whole letter with its
    /// marks in one step; any part removed too much is written back, so a single mark can be deleted on its own.
    func deleteScalars(_ n: Int) {
        guard n > 0, let host = host else { return }
        let start = before
        var cur = start, remaining = n, guardN = 0
        while remaining > 0 && !cur.isEmpty && guardN < n + 4 {
            guardN += 1
            let g = Engine.scalars(String(Engine.string(cur).last.map { String($0) } ?? "")).count
            host.deleteBackward()
            // The system may remove more than one scalar (a whole cluster, or an invisible mark with its letter): measure it.
            let now = before
            var removed = 1
            for k in 1...min(max(4, g + 1), cur.count) {
                let w = Array(cur.dropLast(k).suffix(10))
                if now.count >= w.count && Array(now.suffix(w.count)) == w { removed = k; break }
            }
            cur.removeLast(min(removed, cur.count)); remaining -= removed
        }
        if remaining < 0 {
            let keep = start.count - n
            host.insert(Engine.string(Array(start[(keep + remaining)..<keep])))
        }
    }
    private func apply(_ e: Edit) {
        if e.delete > 0 { deleteScalars(e.delete) }
        if !e.insert.isEmpty { host?.insert(Engine.string(e.insert)) }
    }
    func type(_ s: [U]) {
        // No hidden direction marks: the keyboard types exactly the key; the app
        // sets the direction of each line from its first letter, as for Arabic and Urdu.
        let field = host?.isPlainField != true
        let e = Engine.put(before, s, plain: !field)
        apply(e)
        refreshBar()
    }
    func typeString(_ s: String) { type(Engine.scalars(s)) }
    /// An emoji from the emoji page, typed as it is.
    func typeEmoji(_ e: String) {
        host?.insert(e); refreshBar()
    }
    func pressDelete() {
        let b = before
        if b.isEmpty { host?.deleteBackward() }
        else if b.last == Bidi.RLM {
            // The invisible right-to-left mark goes together with the character before it.
            let c = Array(b.dropLast()); deleteScalars(1 + (c.isEmpty ? 0 : max(1, Engine.deleteLen(c))))
        } else { deleteScalars(Engine.deleteLen(b)) }
        refreshBar()
    }

    // MARK: touches
    private func keyIndex(at p: CGPoint) -> Int? {
        var best: Int?, bd = CGFloat.greatestFiniteMagnitude
        for (i, kv) in keyViews.enumerated() where !(kv.1.kind == .globe) {
            let f = kv.0.frame.insetBy(dx: -3, dy: -6)
            if f.contains(p) { return i }
            let d = hypot(p.x - f.midX, p.y - f.midY)
            if d < bd && p.y > barH { bd = d; best = i }
        }
        return bd < 60 ? best : nil
    }
    private func highlight(_ i: Int, _ on: Bool) {
        let (v, k) = keyViews[i]
        if !on { hidePreview() }
        if k.kind == .ret && blueReturn { v.backgroundColor = on ? UIColor(red: 0, green: 98/255, blue: 204/255, alpha: 1) : .systemBlue; return }
        let normal = k.style == 1 ? fnColor : (k.style == 2 ? markColor : keyColor)
        if on { v.layer.removeAllAnimations(); v.backgroundColor = pressColor }
        else { UIView.animate(withDuration: 0.09, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState]) { v.backgroundColor = normal } }   // 90 ms release fade
    }
    /// Shows the pressed letter in a balloon above the key, as the standard iPhone keyboard does.
    private func showPreview(_ i: Int, _ s: String) {
        hidePreview()
        guard !isPad, page != .emoji, host?.isSecureField != true else { return }
        let kf = keyViews[i].0.frame
        let w = kf.width + 20, h = kf.height + 18
        var x = kf.midX - w / 2
        x = min(max(2, x), bounds.width - w - 2)
        let b = UIView(frame: CGRect(x: x, y: max(0, kf.minY - h - 4), width: w, height: h))
        b.isUserInteractionEnabled = false
        b.backgroundColor = keyColor; b.layer.cornerRadius = 10
        b.layer.shadowColor = UIColor.black.cgColor; b.layer.shadowOpacity = dark ? 0.4 : 0.2; b.layer.shadowRadius = 0; b.layer.shadowOffset = CGSize(width: 0, height: 1.5)
        let l = UILabel(frame: b.bounds); l.textAlignment = .center; l.text = s; l.textColor = ink
        l.font = RK.isScript(Engine.scalars(s).first ?? 0) ? rs(34) : .systemFont(ofSize: 32)
        l.adjustsFontSizeToFitWidth = true; l.minimumScaleFactor = 0.5
        b.addSubview(l); addSubview(b); preview = b
    }
    private func hidePreview() { preview?.removeFromSuperview(); preview = nil }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            if let a = active { finish(a.index, a.touch) }   // fast typing: the earlier key is written now
            guard let i = keyIndex(at: t.location(in: self)) else { continue }
            active = (t, i); highlight(i, true)
            let k = keyViews[i].1
            switch k.kind {
            case .del:
                pressDelete()
                repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
                    self?.repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in self?.pressDelete() }
                }
            case .space:
                spaceDownX = t.location(in: self).x; spaceHeld = false
                // Held still: nothing is typed on release (standard keyboard behaviour).
                holdTimer = Timer.scheduledTimer(withTimeInterval: 0.38, repeats: false) { [weak self] _ in self?.spaceHeld = true }
            case .char(let s):
                showPreview(i, s)
                let o = page == .emoji || page == .en ? [] : KeyboardView.hold(s)
                if !o.isEmpty { holdTimer = Timer.scheduledTimer(withTimeInterval: 0.38, repeats: false) { [weak self] _ in self?.showPopup(i, o) } }
            case .shift:
                let now = Date().timeIntervalSince1970
                shiftLock = now - lastShiftTap < 0.35; lastShiftTap = now
                page = .shift; active = nil; build()
            case .abc where page == .shift:
                let now = Date().timeIntervalSince1970
                if now - lastShiftTap < 0.35 && !shiftLock { shiftLock = true; lastShiftTap = 0; build() }
                else { shiftLock = false; page = .letters; active = nil; build() }
            default: break
            }
        }
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let a = active, touches.contains(a.touch) else { return }
        let p = a.touch.location(in: self)
        if !cursorMode, a.index < keyViews.count, keyViews[a.index].1.kind == .space, abs(p.x - spaceDownX) > 10 {
            // Sliding on the space bar moves the cursor, as on the standard keyboards. The labels stay visible.
            holdTimer?.invalidate(); enterCursorMode()
        }
        if cursorMode { moveCursor(p.x); return }
        if popup != nil { popMove(p); return }
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let a = active, touches.contains(a.touch) else { return }
        finish(a.index, a.touch)
    }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { cancelTouch() }

    private func cancelTouch() {
        holdTimer?.invalidate(); repeatTimer?.invalidate()
        if let a = active, a.index < keyViews.count { highlight(a.index, false) }
        active = nil; closePopup(); hidePreview(); spaceHeld = false
        if cursorMode { cursorMode = false; refreshBar() }
    }
    /// Forgets any finger, hold menu or cursor slide in progress. Called whenever the keyboard is shown or hidden.
    func resetTouch() { cancelTouch(); emojiPanel?.reset() }
    /// The keyboard is shown for a text box: start on its page (Android configure with reset).
    func startInput() {
        cancelTouch(); caps = false; shiftLock = false
        boxKind = host?.keyboardKind ?? ""
        let p = startPage
        if p != page { page = p; build() }
    }

    private func finish(_ i: Int, _ t: UITouch) {
        holdTimer?.invalidate(); repeatTimer?.invalidate()
        active = nil
        if i < keyViews.count { highlight(i, false) }
        let held = spaceHeld; spaceHeld = false
        if cursorMode { cursorMode = false; refreshBar(); return }   // a slide types nothing
        if popup != nil {
            let c = popChoices.indices.contains(popIndex) ? popChoices[popIndex] : nil
            closePopup()
            if let c = c { typeString(c); afterChar() }
            return
        }
        guard i < keyViews.count else { return }
        switch keyViews[i].1.kind {
        case .char(let s): typeString(rohingyaPage ? KeyboardView.mirror(s) : s); afterChar()
        case .space: if !held { type([0x20]); afterChar() }
        case .ret: type([0x0A])
        case .num: page = .num; build()
        case .sym: page = page == .enNum ? .enSym : .sym; build()
        case .abc: if page != .shift { page = englishField || page == .enNum || page == .enSym ? .en : .letters; build() }
        case .enNum: page = .enNum; build()
        case .enShift: caps.toggle(); build()
        case .emoji: page = page == .emoji ? .letters : .emoji; build()
        default: break
        }
    }
    private func afterChar() {
        if page == .shift && !shiftLock { page = .letters; build() }
        else if page == .en && caps { caps = false; build() }
    }

    // MARK: hold menu
    private func showPopup(_ i: Int, _ choices: [String]) {
        guard active?.index == i else { return }
        closePopup(); hidePreview()
        let kf = keyViews[i].0.frame
        let cw = max(kf.width, isPad ? 56 : 44), h: CGFloat = isPad ? 60 : 52
        let w = cw * CGFloat(choices.count) + 8
        var x = kf.midX - w / 2
        x = min(max(4, x), bounds.width - w - 4)
        let p = UIView(frame: CGRect(x: x, y: max(2, kf.minY - h - 6), width: w, height: h))
        p.backgroundColor = dark ? UIColor(red: 99/255, green: 99/255, blue: 102/255, alpha: 1) : .white; p.layer.cornerRadius = 18
        p.layer.shadowColor = UIColor.black.cgColor; p.layer.shadowOpacity = dark ? 0.33 : 0.15; p.layer.shadowRadius = 0; p.layer.shadowOffset = CGSize(width: 0, height: 2)
        popLabels = []
        for (j, c) in choices.enumerated() {
            let l = UILabel(frame: CGRect(x: 4 + CGFloat(j) * cw, y: 4, width: cw, height: h - 8))
            l.text = c; l.textAlignment = .center; l.font = RK.isScript(Engine.scalars(c).first ?? 0) ? rs(isPad ? 30 : 26) : .systemFont(ofSize: 24)
            l.layer.cornerRadius = 10; l.clipsToBounds = true
            p.addSubview(l); popLabels.append(l)
        }
        addSubview(p); popup = p; popChoices = choices; popIndex = 0; paintPop()
    }
    private func popMove(_ pt: CGPoint) {
        guard let p = popup else { return }
        let x = pt.x - p.frame.minX
        for (j, l) in popLabels.enumerated() where x >= l.frame.minX - 2 && x <= l.frame.maxX + 2 { popIndex = j }
        paintPop()
    }
    private func paintPop() {
        for (j, l) in popLabels.enumerated() {
            l.backgroundColor = j == popIndex ? (dark ? UIColor(red: 142/255, green: 142/255, blue: 147/255, alpha: 1) : UIColor(red: 229/255, green: 230/255, blue: 234/255, alpha: 1)) : .clear
            l.textColor = ink
        }
    }
    private func closePopup() { popup?.removeFromSuperview(); popup = nil; popLabels = []; popChoices = [] }

    // MARK: space-bar cursor
    private func enterCursorMode() {
        guard active != nil else { return }
        cursorMode = true; cursorX = spaceDownX
        sugButtons.forEach { $0.setTitle(nil, for: .normal) }
    }
    private func moveCursor(_ x: CGFloat) {
        let step: CGFloat = isPad ? 12 : 9
        while abs(x - cursorX) >= step {
            let left = x < cursorX
            cursorX += left ? -step : step
            // Rohingya is written from right to left: moving the finger left moves the cursor forward in the text.
            let b = before, after = Engine.scalars(host?.textAfter ?? "")
            let near = left ? (after.first ?? b.last) : (b.last ?? after.first)
            let rtl = near.map { RK.isScript($0) || ($0 >= 0x0600 && $0 <= 0x06FF) } ?? false
            let forward = left == rtl
            // The invisible right-to-left mark is stepped over together with the next character, so no slide step seems lost.
            if forward {
                let skip = after.first == Bidi.RLM ? 1 : 0
                let rest = Array(after.dropFirst(skip))
                let n = skip + (rest.isEmpty ? 0 : max(1, Engine.stepForward(rest)))
                if n > 0 { host?.moveCursor(utf16: Engine.string(Array(after[0..<min(n, after.count)])).utf16.count) }
            } else {
                let skip = b.last == Bidi.RLM ? 1 : 0
                let rest = Array(b.dropLast(skip))
                let n = skip + (rest.isEmpty ? 0 : max(1, Engine.stepBack(rest)))
                if n > 0 { host?.moveCursor(utf16: -Engine.string(Array(b[(b.count - min(n, b.count))...])).utf16.count) }
            }
        }
    }

    // MARK: test hooks (used by the self-test only)
    var testEnglishPage: Bool { !rohingyaPage }
    func testShowPage(_ name: String) {
        page = ["shift": .shift, "num": .num, "sym": .sym, "emoji": .emoji, "en": .en, "ennum": .enNum, "ensym": .enSym][name] ?? .letters
        build()
    }
    func testHold(keyLabel: String) {
        layoutIfNeeded()
        if let i = keyViews.firstIndex(where: { $0.1.kind == .char(keyLabel) }) { active = (UITouch(), i); showPopup(i, KeyboardView.hold(keyLabel)) }
    }
}


/// Key icons drawn with the exact paths of the Android KeyboardView.java, so both phones show the same shapes.
enum AIcon {
    private static var cache: [String: UIImage] = [:]
    static func image(_ name: String, _ col: UIColor, pad: Bool) -> UIImage {
        let key = "\(name)|\(col.description)|\(pad)"
        if let i = cache[key] { return i }
        let size = CGSize(width: 34, height: 30)
        let img = UIGraphicsImageRenderer(size: size).image { _ in
            let cx = size.width / 2, cy = size.height / 2, u: CGFloat = pad ? 1.15 : 0.95
            col.setStroke(); col.setFill()
            func P(_ pts: [(CGFloat, CGFloat)], close: Bool) -> UIBezierPath {
                let p = UIBezierPath(); p.lineJoinStyle = .miter; p.lineCapStyle = .butt
                for (i, q) in pts.enumerated() { let pt = CGPoint(x: cx + q.0 * u, y: cy + q.1 * u); if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) } }
                if close { p.close() }
                return p
            }
            func line(_ a: (CGFloat, CGFloat), _ b: (CGFloat, CGFloat), _ w: CGFloat) { let p = P([a, b], close: false); p.lineWidth = w; p.stroke() }
            let parts = name.split(separator: ":").map(String.init)
            switch parts[0] {
            case "shift", "shifton", "lock":
                let dy: CGFloat = parts[0] == "lock" ? -4 / u : 0
                let p = P([(0, -8.5 + dy), (-9, 1 + dy), (-4, 1 + dy), (-4, 8 + dy), (4, 8 + dy), (4, 1 + dy), (9, 1 + dy)], close: true)
                p.lineWidth = 1.6
                if parts[0] != "shift" { p.fill() }
                p.stroke()
                if parts[0] == "lock" {
                    let a: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 9), .foregroundColor: col]
                    let t = NSAttributedString(string: "lock", attributes: a); let ts = t.size()
                    t.draw(at: CGPoint(x: cx - ts.width / 2, y: cy + 13 - ts.height / 2))
                }
            case "del":
                let p = P([(-5, -8), (11, -8), (11, 8), (-5, 8), (-12.5, 0)], close: true); p.lineWidth = 1.6; p.stroke()
                line((-1, -4), (7, 4), 1.6); line((7, -4), (-1, 4), 1.6)
            case "face":
                let c = UIBezierPath(arcCenter: CGPoint(x: cx, y: cy), radius: 9.2 * u, startAngle: 0, endAngle: .pi * 2, clockwise: true); c.lineWidth = 1.5; c.stroke()
                UIBezierPath(arcCenter: CGPoint(x: cx - 3 * u, y: cy - 2 * u), radius: 1.1 * u, startAngle: 0, endAngle: .pi * 2, clockwise: true).fill()
                UIBezierPath(arcCenter: CGPoint(x: cx + 3 * u, y: cy - 2 * u), radius: 1.1 * u, startAngle: 0, endAngle: .pi * 2, clockwise: true).fill()
                let m = UIBezierPath(); m.move(to: CGPoint(x: cx - 3.8 * u, y: cy + 2.2 * u))
                m.addQuadCurve(to: CGPoint(x: cx + 3.8 * u, y: cy + 2.2 * u), controlPoint: CGPoint(x: cx, y: cy + 6.5 * u)); m.lineWidth = 1.5; m.stroke()
            case "globe":
                let r = 9.2 * u
                let c = UIBezierPath(arcCenter: CGPoint(x: cx, y: cy), radius: r, startAngle: 0, endAngle: .pi * 2, clockwise: true); c.lineWidth = 1.6; c.stroke()
                let o = UIBezierPath(ovalIn: CGRect(x: cx - 0.42 * r, y: cy - r, width: 0.84 * r, height: 2 * r)); o.lineWidth = 1.6; o.stroke()
                let y = 0.3 * r, x = (r * r - y * y).squareRoot()
                for yy in [-y, y] { let l = UIBezierPath(); l.move(to: CGPoint(x: cx - x, y: cy + yy)); l.addLine(to: CGPoint(x: cx + x, y: cy + yy)); l.lineWidth = 1.6; l.stroke() }
            case "clock":
                let c = UIBezierPath(arcCenter: CGPoint(x: cx, y: cy), radius: 8, startAngle: 0, endAngle: .pi * 2, clockwise: true); c.lineWidth = 1.5; c.stroke()
                let l = UIBezierPath(); l.move(to: CGPoint(x: cx, y: cy)); l.addLine(to: CGPoint(x: cx, y: cy - 5)); l.move(to: CGPoint(x: cx, y: cy)); l.addLine(to: CGPoint(x: cx + 3.5, y: cy + 2)); l.lineWidth = 1.5; l.stroke()
            default: // "ret:<action>"
                let a = parts.count > 1 ? parts[1] : "ret"
                switch a {
                case "search":
                    let c = UIBezierPath(arcCenter: CGPoint(x: cx - 2 * u, y: cy - 2 * u), radius: 6.5 * u, startAngle: 0, endAngle: .pi * 2, clockwise: true); c.lineWidth = 1.8; c.stroke()
                    line((3, 3), (9, 9), 1.8)
                case "go", "send":
                    line((-9, 0), (8, 0), 1.8); let p = P([(2, -6), (8, 0), (2, 6)], close: false); p.lineWidth = 1.8; p.stroke()
                case "next", "continue":
                    line((-10, 0), (5, 0), 1.8); let p = P([(0, -5), (5, 0), (0, 5)], close: false); p.lineWidth = 1.8; p.stroke(); line((9, -6), (9, 6), 1.8)
                case "done":
                    let p = P([(-8, 0.5), (-3, 5.5), (8, -5.5)], close: false); p.lineWidth = 1.8; p.stroke()
                default:
                    let p = UIBezierPath(); p.lineJoinStyle = .miter
                    p.move(to: CGPoint(x: cx + 9 * u, y: cy - 7 * u)); p.addLine(to: CGPoint(x: cx + 9 * u, y: cy - 1 * u))
                    p.addQuadCurve(to: CGPoint(x: cx + 6 * u, y: cy + 2 * u), controlPoint: CGPoint(x: cx + 9 * u, y: cy + 2 * u))
                    p.addLine(to: CGPoint(x: cx - 9 * u, y: cy + 2 * u))
                    p.move(to: CGPoint(x: cx - 4 * u, y: cy - 3 * u)); p.addLine(to: CGPoint(x: cx - 9 * u, y: cy + 2 * u)); p.addLine(to: CGPoint(x: cx - 4 * u, y: cy + 7 * u))
                    p.lineWidth = 1.8; p.stroke()
                }
            }
        }
        cache[key] = img
        return img
    }
}

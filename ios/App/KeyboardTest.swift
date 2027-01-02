// Test harness for the cloud build: shows the same native keys as the keyboard extension on a text view,
// and runs the self-test that compares real text-view editing with the engine. Started only with -kbtest or -selftest.
import UIKit

final class TextViewHost: TextHost {
    let tv: UITextView
    init(_ tv: UITextView) { self.tv = tv }
    private var cur: Int { tv.selectedRange.location }
    var textBefore: String? { (tv.text as NSString).substring(to: cur) }
    var textAfter: String? { (tv.text as NSString).substring(from: cur) }
    var isPlainField: Bool { false }
    var returnLabel: String? { nil }
    var needsGlobeKey: Bool { false }
    var keyboardKind = ""
    func insert(_ s: String) { tv.insertText(s) }
    func deleteBackward() { tv.deleteBackward() }
    func moveCursor(utf16 offset: Int) { tv.selectedRange = NSRange(location: max(0, min((tv.text as NSString).length, cur + offset)), length: 0) }
    func attachGlobe(_ button: UIButton) {}
}

final class KeyboardTestViewController: UIViewController {
    let tv = UITextView()
    var host: TextViewHost!
    var kv: KeyboardView!

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .white
        tv.font = UIFont(name: KeyboardView.fontName, size: 28); tv.textAlignment = .right
        tv.layer.borderColor = UIColor(red: 0.043, green: 0.4, blue: 0.137, alpha: 1).cgColor; tv.layer.borderWidth = 1.5; tv.layer.cornerRadius = 16
        tv.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tv)
        NSLayoutConstraint.activate([tv.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16), tv.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
                                     tv.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16), tv.heightAnchor.constraint(equalToConstant: 140)])
        host = TextViewHost(tv)
        kv = KeyboardView(host: host)
        tv.font = UIFont(name: KeyboardView.fontName, size: 28)
        let iv = UIInputView(frame: CGRect(x: 0, y: 0, width: view.bounds.width, height: kv.preferredHeight), inputViewStyle: .keyboard)
        kv.frame = iv.bounds; kv.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        iv.addSubview(kv)
        iv.allowsSelfSizing = true
        tv.inputView = iv
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // The real keyboard sits above the home indicator; leave the same space here.
        if let iv = tv.inputView, view.safeAreaInsets.bottom > 0 {
            iv.frame.size.height = kv.preferredHeight + view.safeAreaInsets.bottom
            kv.autoresizingMask = [.flexibleWidth]; kv.frame = CGRect(x: 0, y: 0, width: iv.bounds.width, height: kv.preferredHeight)
        }
        tv.becomeFirstResponder()
        let a = ProcessInfo.processInfo.arguments
        func arg(_ k: String) -> String? { a.firstIndex(of: k).flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil } }
        rtlDiag()
        if a.contains("-selftest") { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.selfTest() }; return }
        if a.contains("-storetour") { DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { self.storeTour() }; return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            if let t = arg("-kbtype") { for k in t.split(separator: " ") { self.press(String(k)) } }
            if let p = arg("-kbpage") { self.kv.testShowPage(p) }
            if let h = arg("-kbhold") { self.kv.testHold(keyLabel: self.decode(h)) }
        }
    }

    func decode(_ k: String) -> String { k.split(separator: ",").map { Engine.string([U($0, radix: 16) ?? 0x20]) }.joined() }
    /// One key press: hex code points joined by commas, "DEL" for the Delete key, "SP" for space.
    func press(_ k: String) {
        switch k {
        case "DEL": kv.pressDelete()
        case "SP": kv.type([0x20])
        default: kv.typeString(decode(k))
        }
    }

    // MARK: right-to-left diagnostics (Documents/rtl.txt): how iOS decides direction for Rohingya text.
    func rtlDiag() {
        var o: [String] = []
        for l in ["rhg", "rhg-Rohg", "rhg_Rohg", "rhg-Rohg-MM", "ar", "ur", "en"] {
            let d = NSLocale.characterDirection(forLanguage: l)
            o.append("characterDirection \(l) = \(d == .rightToLeft ? "RTL" : d == .leftToRight ? "LTR" : "other(\(d.rawValue))")")
        }
        let ro = Engine.string([0x10D0C, 0x10D1F, 0x10D07, 0x10D1D, 0x20, 0x10D0E, 0x10D1F, 0x10D01, 0x10D1D, 0x10D15])
        let ar = "\u{0645}\u{0631}\u{062D}\u{0628}\u{0627}"
        for (n, t) in [("rohingya", ro), ("rlm+rohingya", "\u{200F}" + ro), ("arabic", ar), ("english", "Hello")] {
            let v = UITextView(frame: CGRect(x: 0, y: 0, width: 300, height: 100)); v.text = t; v.textAlignment = .natural
            let wd = v.baseWritingDirection(for: v.beginningOfDocument, in: .forward)
            let dom = NSLinguisticTagger.dominantLanguage(for: t) ?? "nil"
            let ps = NSParagraphStyle.defaultWritingDirection(forLanguage: nil)
            let first = v.firstRect(for: v.textRange(from: v.beginningOfDocument, to: v.endOfDocument)!)
            o.append("\(n): baseWritingDirection=\(wd.rawValue) (0 LTR, 1 RTL) dominantLanguage=\(dom) textRectX=\(Int(first.minX))..\(Int(first.maxX)) defaultDir=\(ps.rawValue)")
        }
        o.append("UIApplication layout = \(UIApplication.shared.userInterfaceLayoutDirection.rawValue)")
        let f = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("rtl.txt")
        try? o.joined(separator: "\n").write(to: f, atomically: true, encoding: .utf8)
    }

    // MARK: store pictures (-storetour): the real keyboard view, 8 states, repeated, 8 s each.
    func storeTour() {
        tv.layer.borderWidth = 0
        let words = Engine.string([0x10D0C, 0x10D1F, 0x10D07, 0x10D1D, 0x10D25, 0x10D1A, 0x10D12, 0x10D19, 0x10D1D, 0x20,
                                   0x10D0E, 0x10D1F, 0x10D01, 0x10D1D, 0x10D15, 0x10D21, 0x10D0C, 0x20,
                                   0x10D00, 0x10D1E, 0x10D25, 0x10D15, 0x10D0F, 0x10D04, 0x10D1E, 0x10D04, 0x10D1F, 0x10D27, 0x10D04, 0x20])
        func base(_ extra: [String] = ["10D11"]) { kv.resetTouch(); kv.testShowPage("letters"); tv.text = words; kv.textDidChange(); extra.forEach(press) }
        func dark(_ on: Bool) {
            let st: UIUserInterfaceStyle = on ? .dark : .light
            view.window?.overrideUserInterfaceStyle = st; tv.inputView?.overrideUserInterfaceStyle = st; kv.overrideUserInterfaceStyle = st
        }
        let steps: [() -> Void] = [
            { dark(false); base() },                                                   // 1 letters + suggestions
            { base(); self.kv.testHold(keyLabel: self.decode("10D18")) },              // 2 Ya hold (Kinna Ya and tones)
            { base(); self.kv.testHold(keyLabel: self.decode("10D11")) },              // 3 consonant hold (Thossi)
            { base(["10D11"]); self.kv.testHold(keyLabel: self.decode("10D1D")) },     // 4 vowel hold (tones)
            { base(); self.kv.testShowPage("shift") },                                 // 5 Shift page
            { base([]); self.tv.text = words + "\n"; self.kv.testShowPage("num"); for k in ["10D34", "2B", "10D35", "3D"] { self.press(k) } }, // 6 sum
            { base(); self.kv.testShowPage("emoji") },                                 // 7 emoji page
            { base(); dark(true) },                                                    // 8 dark mode
        ]
        // The tour repeats until the app is closed; each state stays 8 s, and the number of the state is
        // written to Documents/tour.txt so a picture can be matched to its state.
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("tour.txt")
        var i = 0
        func next() {
            steps[i % steps.count]()
            try? "\(i % steps.count + 1) \(Date().timeIntervalSince1970)".write(to: dir, atomically: true, encoding: .utf8)
            i += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) { next() }
        }
        next()
    }

    // MARK: self-test
    func selfTest() {
        var out: [String] = [], pass = 0, fail = 0
        func check(_ name: String, _ got: String, _ want: String) {
            if got == want { pass += 1 } else { fail += 1; out.append("FAIL \(name): got \(Engine.scalars(got).map { String($0, radix: 16) }) want \(Engine.scalars(want).map { String($0, radix: 16) })") }
        }
        func run(_ keys: [String]) -> String { tv.text = ""; keys.forEach(press); return tv.text }
        // Fixed examples from the manual (permanent rules).
        check("auto Sakin after La", run(["10D01", "10D1D", "10D13", "SP"]), Engine.string([0x10D01, 0x10D1D, 0x10D13, 0x10D22, 0x20]))
        check("no Sakin after Ka", run(["10D11", "SP"]), Engine.string([0x10D11, 0x20]))
        check("tone after vowel", run(["10D11", "10D1D", "10D25"]), Engine.string([0x10D11, 0x10D1D, 0x10D25]))
        check("mark on a consonant (free marks)", run(["10D11", "10D25"]), Engine.string([0x10D11, 0x10D25]))
        check("mark on the carrier (free marks)", run(["10D00", "10D27"]), Engine.string([0x10D00, 0x10D27]))
        check("mark after a space (no limits)", run(["SP", "10D25"]), Engine.string([0x20, 0x10D25]))
        check("delete removes only the mark", run(["10D11", "10D1D", "10D25", "DEL"]), Engine.string([0x10D11, 0x10D1D]))
        check("delete mark after Thossi", run(["10D11", "10D27", "DEL"]), Engine.string([0x10D11]))
        check("double space types two spaces", run(["10D11", "10D1D", "SP", "SP"]), Engine.string([0x10D11, 0x10D1D, 0x20, 0x20]))
        check("marks keep typed order", run(["10D11", "10D1D", "10D26", "10D25"]), Engine.string([0x10D11, 0x10D1D, 0x10D26, 0x10D25]))
        tv.text = ""; kv.testShowPage("emoji"); press("1F44D,1F3FD"); press("DEL"); check("emoji deleted whole", tv.text, ""); kv.testShowPage("letters")
        check("sum offered", Engine.string(Engine.calc(Engine.scalars("4+5=")) ?? []), "9")
        check("Rohingya digits sum", Engine.string(Engine.calc([0x10D34, 0x2B, 0x10D35, 0x3D]) ?? []), Engine.string([0x10D39]))
        check("no result for divide by zero", Engine.calc(Engine.scalars("4/0=")) == nil ? "none" : "some", "none")
        check("Ya hold menu", KeyboardView.hold(Engine.string([0x10D18])).count == 5 ? "5" : "wrong", "5")
        let eg = EmojiPanel.groups(), en = eg.reduce(0) { $0 + $1.items.count }
        check("emoji groups", String(eg.count), "9")
        check("emoji shown (of 1,914)", en >= 1800 ? "many" : "only \(en)", "many")
        check("skin tones on hold", String(eg.count > 1 ? (eg[1].items.first?.count ?? 0) : 0), "6")
        out.append("EMOJI \(en) of 1914 shown on this system")
        // Free marks: no limits, until phone fonts and Unicode are settled.
        // Any mark anywhere (rsk-core FREE_MARKS); marks keep the order typed.
        let S = { (v: [U]) in Engine.string(v) }
        check("two tones on a vowel", run(["10D11", "10D1D", "10D25", "10D24"]), S([0x10D11, 0x10D1D, 0x10D25, 0x10D24]))
        check("three marks on a vowel", run(["10D11", "10D1D", "10D25", "10D24", "10D26"]), S([0x10D11, 0x10D1D, 0x10D25, 0x10D24, 0x10D26]))
        check("tone on Ya", run(["10D18", "10D25"]), S([0x10D18, 0x10D25]))
        check("Thossi on Nakhon Na", run(["10D1D", "10D23", "10D27"]), S([0x10D1D, 0x10D23, 0x10D27]))
        check("Thossi on Kinna Ya", run(["10D19", "10D27"]), S([0x10D19, 0x10D27]))
        check("tone after Thossi", run(["10D18", "10D27", "10D25"]), S([0x10D18, 0x10D27, 0x10D25]))
        check("marks keep typed order (Thossi last)", run(["10D11", "10D1D", "10D25", "10D27"]), S([0x10D11, 0x10D1D, 0x10D25, 0x10D27]))
        check("no Sakin after a tone", run(["10D19", "10D25", "SP"]), S([0x10D19, 0x10D25, 0x20]))
        check("Sakin after Kinna Ya", run(["10D01", "10D1D", "10D19", "SP"]), S([0x10D01, 0x10D1D, 0x10D19, 0x10D22, 0x20]))
        // The keyboard never adds a hidden direction mark.
        check("sign on an empty line: no mark", run(["28"]), S([0x28]))
        check("Rohingya digit on an empty line: no mark", run(["10D31"]), S([0x10D31]))
        check("new line after Rohingya: no mark", run(["10D0C", "A"]), S([0x10D0C, 0x0A]))
        check("Delete removes the line break", run(["10D0C", "A", "DEL"]), S([0x10D0C]))
        // The Sakin key types after any letter, like every other mark.
        check("Sakin after Ba", run(["10D01", "10D22"]), S([0x10D01, 0x10D22]))
        check("Sakin after Ba with Thossi", run(["10D01", "10D27", "10D22"]), S([0x10D01, 0x10D27, 0x10D22]))
        check("Sakin key after Ra", run(["10D0C", "10D22"]), S([0x10D0C, 0x10D22]))
        check("Sakin key after Ka", run(["10D11", "10D22"]), S([0x10D11, 0x10D22]))
        check("Sakin key after a vowel", run(["10D1D", "10D22"]), S([0x10D1D, 0x10D22]))
        check("Sakin key at the start", run(["10D22"]), S([0x10D22]))
        check("Sakin key twice", run(["10D01", "10D22", "10D22"]), S([0x10D01, 0x10D22, 0x10D22]))
        // No hints; layout 1.0 rows (layoutD.json) on the letters and Shift pages.
        check("no hint on Wa", S(KeyboardView.hintFor(0x10D16)), "")
        check("no hint on Ya", S(KeyboardView.hintFor(0x10D18)), "")
        let rowS = { (a: [[U]]) in a.map { r in r.map { String($0, radix: 16) }.joined(separator: " ") }.joined(separator: " / ") }
        check("Layout letters", rowS(KeyboardView.letters),
              "10d1b 10d16 10d20 10d0c 10d03 10d18 10d1f 10d1e 10d21 10d02 / 10d1d 10d0f 10d0a 10d09 10d12 10d07 10d05 10d11 10d13 / 10d0e 10d10 10d06 10d00 10d01 10d15 10d14")
        check("Layout Shift (0 = blank, types nothing)", rowS(KeyboardView.shifted),
              "10d22 10d17 10d25 10d0d 10d04 10d19 0 0 0 0 / 10d26 0 10d0b 0 10d1a 10d24 0 10d08 0 / 0 0 0 10d27 0 10d23 0")
        check("Thossi shown on a dotted circle", KeyboardView.label(S([0x10D27])), S([0x25CC, 0x10D27]))
        check("Sakin shown plain", KeyboardView.label(S([0x10D22])), S([0x10D22]))
        check("Nakhon Na shown plain", KeyboardView.label(S([0x10D23])), S([0x10D23]))
        check("hold Ra gives Rda", KeyboardView.hold(S([0x10D0C])).first ?? "", S([0x10D0D]))
        check("hold Ka gives Kha", KeyboardView.hold(S([0x10D11])).first ?? "", S([0x10D08]))
        check("hold dash gives only the long dash", KeyboardView.hold("-").joined(separator: " "), "\u{2014}")
        tv.text = ""; kv.typeEmoji(S([0x1F44D])); check("emoji on an empty line: no mark", tv.text, S([0x1F44D]))
        // Mirrored brackets on the Rohingya pages.
        check("bracket ( types )", KeyboardView.mirror("("), ")")
        check("bracket ] types [", KeyboardView.mirror("]"), "[")
        check("bracket < types >", KeyboardView.mirror("<"), ">")
        check("other keys not mirrored", KeyboardView.mirror("!"), "!")
        check("sign after Rohingya in an English line: no mark", run(["48", "69", "SP", "10D0C", "21"]), S([0x48, 0x69, 0x20, 0x10D0C, 0x21]))
        check("sign after Rohingya in a Rohingya line needs no mark", run(["10D0C", "21"]), S([0x10D0C, 0x21]))
        check("sign after English needs no mark", run(["48", "21"]), S([0x48, 0x21]))
        check("space after Rohingya in an English line needs no mark", run(["48", "SP", "10D0C", "SP"]), S([0x48, 0x20, 0x10D0C, 0x20]))
        check("digit after Rohingya in an English line needs no mark", run(["48", "SP", "10D0C", "31"]), S([0x48, 0x20, 0x10D0C, 0x31]))
        // Moving between boxes: English keys in web, e-mail and password boxes, Rohingya keys again in any other box.
        let lang = { self.kv.testEnglishPage ? "en" : "rhg" }
        host.keyboardKind = ""; kv.startInput(); kv.textDidChange(); check("plain box: Rohingya keys", lang(), "rhg")
        for kind in ["email", "web", "pass"] {
            host.keyboardKind = kind; kv.startInput(); check("\(kind) box shown: English keys", lang(), "en")
            host.keyboardKind = ""; kv.textDidChange(); check("plain box after \(kind) (shown): Rohingya keys", lang(), "rhg")
            host.keyboardKind = kind; kv.textDidChange(); check("\(kind) box on a text change: English keys", lang(), "en")
            host.keyboardKind = ""; kv.startInput(); check("plain box shown after \(kind): Rohingya keys", lang(), "rhg")
        }
        kv.testShowPage("num"); kv.textDidChange(); check("same box keeps the page in use", lang(), "rhg"); kv.testShowPage("letters")
        // Random typing: the text view must always equal the engine's own result.
        var rng = SystemRandomNumberGenerator()
        let keys: [U] = Array(0x10D00...0x10D1B) + Array(0x10D1D...0x10D27) + [0x20, 0x06D4, 0x060C, 0x2D, 0x2E]
        for round in 0..<300 {
            tv.text = ""
            var model: [U] = []
            for step in 0..<Int.random(in: 4...30, using: &rng) {
                if Int.random(in: 0..<6, using: &rng) == 0 {
                    kv.pressDelete()
                    if model.last == Bidi.RLM { let c = Array(model.dropLast()); model.removeLast(1 + (c.isEmpty ? 0 : max(1, Engine.deleteLen(c)))) }
                    else if !model.isEmpty { model.removeLast(Engine.deleteLen(model)) }
                } else {
                    let k = keys.randomElement(using: &rng)!
                    kv.type([k])
                    let e = Engine.put(model, [k], plain: false)
                    model.removeLast(e.delete); model += e.insert
                }
                if tv.text != Engine.string(model) { check("random \(round).\(step)", tv.text, Engine.string(model)); break }
            }
            if tv.text == Engine.string(model) { pass += 1 }
        }
        // Space-bar cursor: moving the cursor never stops inside a letter and its marks.
        tv.text = Engine.string([0x10D11, 0x10D1D, 0x10D25, 0x10D13, 0x10D22])
        tv.selectedRange = NSRange(location: (tv.text as NSString).length, length: 0)
        check("cursor steps over a letter with its mark", String(Engine.stepBack(Engine.scalars(tv.text))) + "," + String(Engine.stepBack(Array(Engine.scalars(tv.text).dropLast(2)))), "2,2")
        let speed = Date()
        tv.text = ""
        for _ in 0..<500 { kv.type([0x10D11]); kv.type([0x10D1D]) }
        let ms = Date().timeIntervalSince(speed) * 1000 / 1000
        out.insert("SELFTEST \(fail == 0 ? "PASS" : "FAIL") \(pass) passed, \(fail) failed; average key press \(String(format: "%.2f", ms)) ms", at: 0)
        let s = out.joined(separator: "\n")
        print(s)
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("selftest.txt")
        try? s.write(to: url, atomically: true, encoding: .utf8)
        tv.text = Engine.string([0x10D0C, 0x10D1F, 0x10D07, 0x10D1D, 0x10D25, 0x10D1A, 0x10D12, 0x10D19, 0x10D1D, 0x20])
        // Pictures after the test (test app only): a second keyboard view placed in the screen is drawn into PNG files
        // kb-<page>-<light|dark>.png in Documents, so the look can be compared with Android without the system keyboard.
        press("10D11")
        let pk = KeyboardView(host: host)
        let h = pk.preferredHeight
        pk.frame = CGRect(x: 0, y: view.bounds.height - h - view.safeAreaInsets.bottom, width: view.bounds.width, height: h)
        view.addSubview(pk)
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let steps: [(String, UIUserInterfaceStyle)] = [("letters", .light), ("shift", .light), ("num", .light), ("emoji", .light),
                                                       ("letters", .dark), ("shift", .dark), ("num", .dark), ("emoji", .dark)]
        for (i, st) in steps.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2 * Double(i) + 0.3) {
                pk.overrideUserInterfaceStyle = st.1
                pk.testShowPage(st.0); pk.setNeedsLayout(); pk.layoutIfNeeded()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2 * Double(i) + 1.0) {
                let f = UIGraphicsImageRendererFormat(); f.scale = 3
                let img = UIGraphicsImageRenderer(bounds: pk.bounds, format: f).image { _ in _ = pk.drawHierarchy(in: pk.bounds, afterScreenUpdates: true) }
                try? img.pngData()?.write(to: dir.appendingPathComponent("kb-\(st.0)-\(st.1 == .dark ? "dark" : "light").png"))
            }
        }
    }
}

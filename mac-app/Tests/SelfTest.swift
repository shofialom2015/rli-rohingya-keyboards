// Rohingya Phonetic Keyboard for Mac (App Store edition): built-in check of every key, and pictures of the windows.
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
import Cocoa

/// This file is compiled into the build made for the automatic checks only (build.sh with TEST_BUILD=1); the build
/// for the App Store does not contain it.
///
/// Started with `--selftest`, the application reads a test file from standard input, presses the keys in the real
/// writing area and on the real key chart, writes a report to standard output and ends with status 0 or 1.
///
/// The test file is JSON: `sequences` is a list of `[[[key code, Carbon modifiers], ...], expected text]` (as written
/// by desktop/mac/test/make-expect.py) and `layout` is the locked layoutD.json (`key name: [plain, Shift, ...]`).
enum SelfTest {
    private static let carbonShift = 0x200
    private static let carbonOption = 0x800

    private static func keyEvent(_ keyCode: UInt16, _ flags: NSEvent.ModifierFlags, in window: NSWindow) -> NSEvent? {
        // Return, Tab and Delete are found by macOS through their character; the keys of the layout go by key code.
        let characters = [36: "\r", 76: "\u{3}", 48: "\t", 51: "\u{7F}"][Int(keyCode)] ?? ""
        return NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                                windowNumber: window.windowNumber, context: nil, characters: characters,
                                charactersIgnoringModifiers: characters, isARepeat: false, keyCode: keyCode)
    }

    private static func scalars(_ text: String) -> String {
        text.unicodeScalars.map { String(format: "U+%04X", $0.value) }.joined(separator: " ")
    }

    static func run(_ main: MainWindowController) -> Bool {
        let input = FileHandle.standardInput.readDataToEndOfFile()
        guard let root = try? JSONSerialization.jsonObject(with: input) as? [String: Any],
              let sequences = root["sequences"] as? [[Any]],
              let layout = root["layout"] as? [String: [Any]],
              let window = main.window else {
            print("FAIL: no test file on standard input")
            return false
        }
        let view = main.writingView
        let chart = main.chart
        var failures = 0
        func fail(_ message: String) {
            failures += 1
            if failures <= 40 { print("FAIL: \(message)") }
        }
        func clear() {
            view.string = ""
            view.setSelectedRange(NSRange(location: 0, length: 0))
        }

        // 1. Key presses in the writing area, exactly as they arrive from the Mac's keyboard.
        main.language = .rohingya
        var pressed = 0
        for entry in sequences {
            guard entry.count == 2, let keys = entry[0] as? [[Int]], let expected = entry[1] as? String else {
                fail("unreadable sequence")
                continue
            }
            clear()
            for key in keys where key.count == 2 {
                var flags: NSEvent.ModifierFlags = []
                if key[1] & carbonShift != 0 { flags.insert(.shift) }
                if key[1] & carbonOption != 0 { flags.insert(.option) }
                if let event = keyEvent(UInt16(key[0]), flags, in: window) {
                    view.keyDown(with: event)
                    pressed += 1
                }
            }
            if view.string != expected {
                fail("keys \(keys) typed \(scalars(view.string)), expected \(scalars(expected))")
            }
        }
        print("writing area: \(sequences.count) key sequences, \(pressed) key presses")

        // 2. The key chart shows the locked layout, and a click on a key types what the key shows.
        let keys = KeyTable.characterKeys
        if keys.count != layout.count { fail("the chart has \(keys.count) keys, the layout \(layout.count)") }
        var shown = 0
        for key in keys {
            guard case let .character(name, _) = key.role, let levels = layout[name], levels.count >= 2 else {
                fail("key missing in the layout")
                continue
            }
            for (level, shift) in [false, true].enumerated() {
                chart.heldShift = shift
                let expected = levels[level] as? String
                let character = chart.character(for: key)
                if character != expected {
                    fail("chart \(name) level \(level) shows \(scalars(character ?? "")), expected \(scalars(expected ?? ""))")
                }
                clear()
                chart.click(key)
                if view.string != (expected ?? "") {
                    fail("click \(name) level \(level) typed \(scalars(view.string)), expected \(scalars(expected ?? ""))")
                }
                shown += 1
            }
        }
        chart.heldShift = false
        print("key chart: \(shown) key faces shown and clicked")

        // 3. Clicked Shift stays down for one character only.
        clear()
        if let shiftKey = KeyTable.rows.flatMap({ $0 }).first(where: { $0.role == .shift }),
           let keyS = keys.first(where: { $0.keyCode == 1 }), let levels = layout["KeyS"] {
            chart.click(shiftKey)
            chart.click(keyS)
            chart.click(keyS)
            let expected = ((levels[1] as? String) ?? "") + ((levels[0] as? String) ?? "")
            if view.string != expected { fail("clicked Shift: typed \(scalars(view.string)), expected \(scalars(expected))") }
        } else {
            fail("Shift or S missing on the chart")
        }

        // 4. Return and Tab give the word its automatic Sakin before the new line or the tab.
        let vowelA = "\u{10D1D}", ba = "\u{10D01}", sakin = "\u{10D22}"
        for (keyCode, ending) in [(UInt16(36), "\n"), (UInt16(48), "\t")] {
            clear()
            for code in [UInt16(0), UInt16(11), keyCode] {
                if let event = keyEvent(code, [], in: window) { view.keyDown(with: event) }
            }
            let expected = vowelA + ba + sakin + ending
            if view.string != expected { fail("key \(keyCode): typed \(scalars(view.string)), expected \(scalars(expected))") }
        }

        // 5. A key typed over a selection replaces it, and typing in the middle of the text keeps both sides.
        clear()
        view.insertText("abc", replacementRange: NSRange(location: 0, length: 0))
        view.setSelectedRange(NSRange(location: 1, length: 1))
        if let event = keyEvent(11, [], in: window) { view.keyDown(with: event) }
        if view.string != "a" + ba + "c" { fail("selection: typed \(scalars(view.string))") }

        // 6. English: the chart shows and types the English level, and the engine leaves the Mac's keys alone.
        main.language = .english
        clear()
        if let keyQ = keys.first(where: { $0.keyCode == 12 }) {
            if chart.character(for: keyQ) != "q" { fail("English chart Q shows \(chart.character(for: keyQ) ?? "nothing")") }
            chart.click(keyQ)
            if view.string != "q" { fail("English click Q typed \(scalars(view.string))") }
        }
        // English from the Mac's keys: letters, Shift, Caps Lock (letters only), and Option left to macOS.
        let english: [(UInt16, NSEvent.ModifierFlags, String)] = [
            (0, [], "a"), (0, .shift, "A"), (0, .capsLock, "A"), (0, [.capsLock, .shift], "A"),
            (18, [], "1"), (18, .capsLock, "1"), (18, .shift, "!"), (33, [], "["), (30, .shift, "}"),
        ]
        for (keyCode, flags, expected) in english {
            clear()
            if let event = keyEvent(keyCode, flags, in: window) { view.keyDown(with: event) }
            if view.string != expected {
                fail("English key \(keyCode) flags \(flags.rawValue) typed \(scalars(view.string)), expected \(expected)")
            }
        }
        chart.capsLock = true
        if let keyQ = keys.first(where: { $0.keyCode == 12 }), let key1 = keys.first(where: { $0.keyCode == 18 }) {
            if chart.character(for: keyQ) != "Q" { fail("English chart with Caps Lock shows \(chart.character(for: keyQ) ?? "nothing") on Q") }
            if chart.character(for: key1) != "1" { fail("English chart with Caps Lock shows \(chart.character(for: key1) ?? "nothing") on 1") }
        }
        chart.capsLock = false
        main.language = .rohingya
        print("English: \(english.count) key presses")

        // Shift clicked on the chart counts for the next key of the Mac's keyboard, once.
        clear()
        if let shiftKey = KeyTable.rows.flatMap({ $0 }).first(where: { $0.role == .shift }), let levels = layout["KeyS"] {
            chart.click(shiftKey)
            for _ in 0..<2 {
                if let event = keyEvent(1, [], in: window) { view.keyDown(with: event) }
            }
            let expected = ((levels[1] as? String) ?? "") + ((levels[0] as? String) ?? "")
            if view.string != expected { fail("clicked Shift, real key: typed \(scalars(view.string)), expected \(scalars(expected))") }
            if chart.latchedShift { fail("clicked Shift stayed down") }
        }

        // Caps Lock changes nothing in Rohingya, and Escape types nothing.
        clear()
        let quietKeys: [(UInt16, NSEvent.ModifierFlags)] = [(11, .capsLock), (53, [])]
        for (keyCode, flags) in quietKeys {
            if let event = keyEvent(keyCode, flags, in: window) { view.keyDown(with: event) }
        }
        if view.string != ba { fail("Caps Lock and Escape: typed \(scalars(view.string))") }

        // Copy All leaves the clipboard alone while there is no text, and copies the whole text when there is.
        clear()
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString("kept", forType: .string)
        main.copyAll(nil)
        if pasteboard.string(forType: .string) != "kept" { fail("Copy All with no text changed the clipboard") }
        view.insertText(ba + vowelA, replacementRange: NSRange(location: 0, length: 0))
        main.copyAll(nil)
        if pasteboard.string(forType: .string) != ba + vowelA { fail("Copy All did not copy the text") }
        pasteboard.clearContents()

        // Nothing is asked at closing while the writing area is empty.
        clear()
        if !main.mayDiscardText() { fail("closing with no text was refused") }

        // The writing area is as wide as what is seen of it, at the starting size and at the smallest size.
        for size in [NSSize(width: 960, height: 720), NSSize(width: 720, height: 560)] {
            window.setContentSize(size)
            window.contentView?.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
            let seen = main.scrollView.contentSize.width
            print("writing area at window width \(Int(window.frame.width)): \(Int(view.frame.width)) wide, \(Int(seen)) seen")
            if abs(view.frame.width - seen) > 1 { fail("the writing area is \(view.frame.width) wide, \(seen) is seen") }
        }
        window.setContentSize(NSSize(width: 960, height: 720))

        // Suggestions belong to the word before the cursor: they follow the cursor, and a chosen word takes the place
        // of the word being typed. Checked only in a build that carries a word list.
        clear()
        for code in [UInt16(15), UInt16(32), UInt16(4)] {
            if let event = keyEvent(code, [], in: window) { view.keyDown(with: event) }
        }
        let offered = main.shownSuggestions
        if offered.isEmpty {
            print("suggestions: not checked, this build carries no word list")
        } else {
            let typed = view.string
            view.setSelectedRange(NSRange(location: 0, length: 0))
            if !main.shownSuggestions.isEmpty { fail("suggestions stayed after the cursor left the word") }
            view.setSelectedRange(NSRange(location: (typed as NSString).length, length: 0))
            if main.shownSuggestions != offered { fail("suggestions did not return with the cursor") }
            view.pick(offered[0])
            if !view.string.hasPrefix(offered[0]) || view.string.hasPrefix(typed + offered[0]) {
                fail("chosen word: the text is \(scalars(view.string))")
            }
            print("suggestions: \(offered.count) offered, followed the cursor, first choice put in place of the word")
        }

        // VoiceOver finds every key of the chart as a button with a name.
        let elements = chart.accessibilityChildren() ?? []
        let allKeys = KeyTable.rows.flatMap { $0 }
        if elements.count != allKeys.count { fail("VoiceOver: \(elements.count) keys, the chart has \(allKeys.count)") }
        if allKeys.contains(where: { chart.spokenName(of: $0).isEmpty }) { fail("VoiceOver: a key has no name") }
        print("VoiceOver: \(elements.count) keys with names")

        // 7. The font of Rohingya Script is the one carried in the application.
        clear()
        let fontName = view.font?.fontName ?? "none"
        if fontName != WritingView.fontName { fail("writing font is \(fontName)") }
        print("writing font: \(fontName), base direction \(view.baseWritingDirection == .rightToLeft ? "right to left" : "other")")
        if view.baseWritingDirection != .rightToLeft { fail("the writing area does not run from right to left") }

        print("sandbox: \(ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] ?? "not sandboxed")")
        print("word suggestions in this build: \(Engine.suggestions(before: "\u{10D0C}", count: 3).isEmpty ? "none" : "present")")
        print(failures == 0 ? "RESULT: PASS" : "RESULT: FAIL (\(failures))")
        return failures == 0
    }
}

/// Started with `--pictures <name>`, the application draws its windows into PNG files in a folder of that name
/// inside its own temporary folder, prints the path of the folder and ends.
enum Pictures {
    private static func save(_ view: NSView, _ name: String, in folder: URL) {
        view.window?.displayIfNeeded()
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        try? bitmap.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(name + ".png"))
    }

    private static func settle() {
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.4))
    }

    static func make(main: MainWindowController, help: HelpWindowController, folderName: String) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(folderName, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard let window = main.window, let frame = window.contentView?.superview else { return }
        window.setContentSize(NSSize(width: 960, height: 720))
        settle()
        save(frame, "1-empty", in: folder)
        for keyCode: UInt16 in [15, 32, 4] { main.writingView.typeKey(keyCode: keyCode, shift: false, option: false) }
        settle()
        save(frame, "1-suggestions", in: folder)
        main.writingView.clearAll()

        // The word "Rohingya" in Rohingya Script, typed key by key: R U H A Tela Nga G Kinna-Ya A.
        let word: [(UInt16, Bool)] = [(15, false), (32, false), (4, false), (0, false), (3, true), (5, true),
                                      (5, false), (16, true), (0, false), (49, false)]
        for _ in 0..<3 {
            for (keyCode, shift) in word { main.writingView.typeKey(keyCode: keyCode, shift: shift, option: false) }
        }
        settle()
        save(frame, "2-typed", in: folder)
        main.chart.heldShift = true
        settle()
        save(frame, "3-shift", in: folder)
        main.chart.heldShift = false
        main.chart.heldOption = true
        settle()
        save(frame, "4-option", in: folder)
        main.chart.heldOption = false
        main.language = .english
        settle()
        save(frame, "5-english", in: folder)
        main.language = .rohingya
        main.setChartVisible(false)
        settle()
        save(frame, "6-chart-hidden", in: folder)
        main.setChartVisible(true)
        window.setContentSize(NSSize(width: 720, height: 560))
        settle()
        save(frame, "7-smallest", in: folder)
        window.setContentSize(NSSize(width: 960, height: 720))
        NSApp.appearance = NSAppearance(named: .darkAqua)
        settle()
        save(frame, "8-dark", in: folder)
        NSApp.appearance = nil

        // Pictures at a size the Mac App Store takes for its product page (1440 by 900).
        window.setFrame(NSRect(x: 0, y: 0, width: 1440, height: 900), display: true)
        main.writingView.fontSize = 44
        settle()
        save(frame, "store-1-typing", in: folder)
        main.chart.heldShift = true
        settle()
        save(frame, "store-2-shift", in: folder)
        main.chart.heldShift = false
        main.language = .english
        settle()
        save(frame, "store-3-english", in: folder)
        main.language = .rohingya
        NSApp.appearance = NSAppearance(named: .darkAqua)
        settle()
        save(frame, "store-4-dark", in: folder)
        NSApp.appearance = nil
        main.writingView.fontSize = WritingView.defaultFontSize

        help.showWindow(nil)
        settle()
        if let helpFrame = help.window?.contentView?.superview { save(helpFrame, "9-help", in: folder) }
        print(folder.path)
    }
}

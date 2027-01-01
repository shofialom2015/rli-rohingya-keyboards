// Rohingya Phonetic Keyboard for Mac: one key press -> the RLI engine (rsk.h) -> text in the app.
// Nothing typed is stored or sent; there is no network code.
import Cocoa
import Carbon
import InputMethodKit

@objc(RLIInputController)
class RLIInputController: IMKInputController {
    /// Text we typed, used when the app does not share the text before the cursor.
    private var buffer = ""
    /// Word suggestions now shown (same list and rules as the phone), and the highlighted one (-1: none).
    /// Click a word, or press Up arrow to step into the row, Left/Right to move, Return or Space to choose,
    /// Escape to close. Without Up arrow every key types as usual.
    private var words: [String] = []
    private var sel = -1

    private func hideSuggestions() {
        words = []; sel = -1
        candidatesWindow?.hide()
    }
    private func showSuggestions(for before: String) {
        words = []; sel = -1
        if let p = before.withCString({ rsk_suggest($0, 3, 0) }) {
            words = String(cString: p).split(separator: "\u{1}").map(String.init)
            rsk_free(p)
        }
        guard !words.isEmpty, let c = candidatesWindow else { candidatesWindow?.hide(); return }
        c.update()
        c.show(kIMKLocateCandidatesBelowHint)
    }
    private func highlight() {
        guard let c = candidatesWindow, sel >= 0, sel < words.count else { return }
        c.selectCandidate(withIdentifier: c.candidateStringIdentifier(words[sel]))
    }
    private func pick(_ word: String, _ client: IMKTextInput) {
        let r = before(client).withCString { b in word.withCString { rsk_pick(b, $0) } }
        apply(r, client)
        hideSuggestions()
    }
    override func candidates(_ sender: Any!) -> [Any]! { return words }
    override func candidateSelected(_ candidateString: NSAttributedString!) {
        guard let s = candidateString?.string, let client = self.client() else { return }
        pick(s, client)
    }

    private func before(_ client: IMKTextInput) -> String {
        let sel = client.selectedRange()
        if sel.location != NSNotFound {
            let start = max(0, sel.location - 64)
            let want = NSRange(location: start, length: sel.location - start)
            if let a = client.attributedSubstring(from: want) { return a.string }
            var actual = NSRange(location: NSNotFound, length: 0)
            if let s: String = client.string(from: want, actualRange: &actual) { return s }
        }
        return String(buffer.suffix(64))
    }

    private func apply(_ r: RskResult, _ client: IMKTextInput) {
        var text = ""
        if let p = r.insert { text = String(cString: p); rsk_free(p) }
        guard r.action == 2 else { return }
        let sel = client.selectedRange()
        let del = Int(r.delete_utf16)
        var range = NSRange(location: NSNotFound, length: NSNotFound)
        if del > 0 && sel.location != NSNotFound && sel.location >= del {
            range = NSRange(location: sel.location - del, length: del + (sel.length == NSNotFound ? 0 : sel.length))
        }
        client.insertText(text, replacementRange: range)
        if del > 0 { buffer = String(buffer.dropLast(Int(r.delete_chars))) }
        buffer = String((buffer + text).suffix(64))
    }

    override func handle(_ event: NSEvent!, client sender: Any!) -> Bool {
        guard let event = event, event.type == .keyDown, let client = sender as? IMKTextInput else { return false }
        let f = event.modifierFlags
        if f.contains(.command) || f.contains(.control) { buffer = ""; hideSuggestions(); return false }   // shortcuts go to the app
        let code = event.keyCode
        // The suggestion row: Up arrow steps in, Left/Right move, Return/Space choose, Escape closes.
        if !words.isEmpty && !f.contains(.shift) && !f.contains(.option) {
            if sel < 0 && code == 126 { sel = 0; highlight(); return true }
            if sel >= 0 {
                switch code {
                case 123, 126: if sel > 0 { sel -= 1 }; highlight(); return true
                case 124, 125: if sel < words.count - 1 { sel += 1 }; highlight(); return true
                case 36, 76, 49: pick(words[sel], client); return true
                case 53: hideSuggestions(); return true
                default: sel = -1      // any other key: leave the row and type as usual
                }
            }
        }
        switch code {
        case 36, 76, 48:   // Return, Enter, Tab: add the automatic Sakin, then let the app have the key
            let r = before(client).withCString { rsk_end_of_line($0, 0) }
            apply(r, client)
            buffer = ""
            hideSuggestions()
            return false
        case 51:           // Delete: the app deletes; the suggestions follow the shorter word
            buffer = String(buffer.dropLast())
            var b = before(client)
            if !b.isEmpty { b.removeLast() }
            showSuggestions(for: b)
            return false
        case 123, 124, 125, 126, 115, 119, 116, 121, 53:   // arrows, Home, End, Page Up/Down, Escape
            buffer = ""
            hideSuggestions()
            return false
        default: break
        }
        let mods: UInt32 = (f.contains(.shift) ? 1 : 0) | (f.contains(.option) ? 2 : 0)
        let b = before(client)
        let r = b.withCString { rsk_press($0, 1, UInt32(code), mods, 0) }
        switch r.action {
        case 0: if let p = r.insert { rsk_free(p) }; hideSuggestions(); return false
        case 1: if let p = r.insert { rsk_free(p) }; return true
        default:
            // The text before the cursor after this key: the old text minus what is deleted, plus what is inserted.
            let ins = r.insert.map { String(cString: $0) } ?? ""
            let after = String(b.unicodeScalars.dropLast(Int(r.delete_chars)).map(Character.init)) + ins
            apply(r, client)
            showSuggestions(for: after)
            return true
        }
    }

    override func activateServer(_ sender: Any!) {
        buffer = ""
        // The Keyboard Viewer draws the keys of a key layout. The keys themselves are still read by their position.
        (sender as? IMKTextInput)?.overrideKeyboard(withKeyboardNamed: RLIInputController.viewerLayout())
    }

    /// The installed plain layout of the same design, by the name macOS knows it under; the name the layout gives
    /// itself when macOS does not list it yet.
    private static func viewerLayout() -> String {
        let filter = [kTISPropertyBundleID as String: TurnOn.layoutBundle] as CFDictionary
        if let list = TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource],
           let first = list.first, let value = TISGetInputSourceProperty(first, kTISPropertyInputSourceID) {
            return Unmanaged<CFString>.fromOpaque(value).takeUnretainedValue() as String
        }
        return "org.rohingyalanguageinstitute.keylayout.rli-rohingya-phonetic"
    }
    override func deactivateServer(_ sender: Any!) { buffer = ""; hideSuggestions() }
}

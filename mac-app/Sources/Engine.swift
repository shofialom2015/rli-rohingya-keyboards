// Rohingya Phonetic Keyboard for Mac (App Store edition): bridge to the typing engine (rsk.h).
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
import Foundation

/// One answer of the engine to a key press.
enum KeyOutcome: Equatable {
    /// Not a key of the layout: macOS handles it as usual.
    case passThrough
    /// A key of the layout that types nothing at this level.
    case nothing
    /// Remove `deleteUTF16` UTF-16 units before the cursor, then insert `text`.
    case edit(deleteUTF16: Int, text: String)
}

/// The engine shared with every other edition of the keyboard. It keeps no state: each call receives the text
/// before the cursor and answers with the edit to make. Nothing is stored and nothing is sent.
enum Engine {
    /// Platform number of macOS in the engine's key table.
    private static let mac: Int32 = 1
    /// The engine reads at most this many characters before the cursor.
    static let contextLength = 64

    private static func outcome(_ result: RskResult) -> KeyOutcome {
        var text = ""
        if let pointer = result.insert {
            text = String(cString: pointer)
            rsk_free(pointer)
        }
        switch result.action {
        case 2: return .edit(deleteUTF16: Int(result.delete_utf16), text: text)
        case 1: return .nothing
        default: return .passThrough
        }
    }

    /// A key press. `plain` switches the writing rules off, so that the key gives its own character only.
    static func press(before: String, keyCode: UInt16, shift: Bool, option: Bool, plain: Bool = false) -> KeyOutcome {
        let modifiers: UInt32 = (shift ? 1 : 0) | (option ? 2 : 0)
        return outcome(before.withCString { rsk_press($0, mac, UInt32(keyCode), modifiers, plain ? 1 : 0) })
    }

    /// Before Return or Tab: the automatic Sakin of the word that ends there, if it takes one.
    static func endOfLine(before: String) -> KeyOutcome {
        outcome(before.withCString { rsk_end_of_line($0, 0) })
    }

    /// Up to `count` word suggestions for the word before the cursor. Empty when the build carries no word list.
    static func suggestions(before: String, count: Int) -> [String] {
        guard let pointer = before.withCString({ rsk_suggest($0, UInt32(count), 0) }) else { return [] }
        defer { rsk_free(pointer) }
        return String(cString: pointer).split(separator: "\u{1}").map(String.init)
    }

    /// The edit that puts a chosen suggestion in place of the word being typed.
    static func pick(before: String, word: String) -> KeyOutcome {
        outcome(before.withCString { context in word.withCString { rsk_pick(context, $0) } })
    }

    /// The character a key gives by itself at a level, or nil when it gives none.
    static func character(keyCode: UInt16, shift: Bool, option: Bool) -> String? {
        if case let .edit(_, text) = press(before: "", keyCode: keyCode, shift: shift, option: option, plain: true) {
            return text.isEmpty ? nil : text
        }
        return nil
    }
}

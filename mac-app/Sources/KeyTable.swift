// Rohingya Phonetic Keyboard for Mac (App Store edition): the keys of a Mac keyboard as the key chart draws them.
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
import Foundation

/// What a key of the chart does.
enum KeyRole: Equatable {
    /// A key of the layout. `name` is its name in layoutD.json; `english` is its US legend.
    case character(name: String, english: String)
    case delete, tab, capsLock, returnKey, shift, function, control, option, command, space
    case arrow(String)
}

/// One key of the chart: its macOS virtual key code, its width in key units and its role.
struct ChartKey {
    let keyCode: UInt16
    let width: Double
    let role: KeyRole

    fileprivate static func character(_ name: String, _ keyCode: UInt16, _ english: String) -> ChartKey {
        ChartKey(keyCode: keyCode, width: 1, role: .character(name: name, english: english))
    }
}

/// The US (ANSI) Mac keyboard, row by row. Every row is 14.5 key units wide.
enum KeyTable {
    static let rows: [[ChartKey]] = [
        [
            .character("Backquote", 50, "`"), .character("Digit1", 18, "1"), .character("Digit2", 19, "2"),
            .character("Digit3", 20, "3"), .character("Digit4", 21, "4"), .character("Digit5", 23, "5"),
            .character("Digit6", 22, "6"), .character("Digit7", 26, "7"), .character("Digit8", 28, "8"),
            .character("Digit9", 25, "9"), .character("Digit0", 29, "0"), .character("Minus", 27, "-"),
            .character("Equal", 24, "="), ChartKey(keyCode: 51, width: 1.5, role: .delete),
        ],
        [
            ChartKey(keyCode: 48, width: 1.5, role: .tab),
            .character("KeyQ", 12, "Q"), .character("KeyW", 13, "W"), .character("KeyE", 14, "E"),
            .character("KeyR", 15, "R"), .character("KeyT", 17, "T"), .character("KeyY", 16, "Y"),
            .character("KeyU", 32, "U"), .character("KeyI", 34, "I"), .character("KeyO", 31, "O"),
            .character("KeyP", 35, "P"), .character("BracketLeft", 33, "["), .character("BracketRight", 30, "]"),
            .character("Backslash", 42, "\\"),
        ],
        [
            ChartKey(keyCode: 57, width: 1.75, role: .capsLock),
            .character("KeyA", 0, "A"), .character("KeyS", 1, "S"), .character("KeyD", 2, "D"),
            .character("KeyF", 3, "F"), .character("KeyG", 5, "G"), .character("KeyH", 4, "H"),
            .character("KeyJ", 38, "J"), .character("KeyK", 40, "K"), .character("KeyL", 37, "L"),
            .character("Semicolon", 41, ";"), .character("Quote", 39, "'"),
            ChartKey(keyCode: 36, width: 1.75, role: .returnKey),
        ],
        [
            ChartKey(keyCode: 56, width: 2.25, role: .shift),
            .character("KeyZ", 6, "Z"), .character("KeyX", 7, "X"), .character("KeyC", 8, "C"),
            .character("KeyV", 9, "V"), .character("KeyB", 11, "B"), .character("KeyN", 45, "N"),
            .character("KeyM", 46, "M"), .character("Comma", 43, ","), .character("Period", 47, "."),
            .character("Slash", 44, "/"), ChartKey(keyCode: 60, width: 2.25, role: .shift),
        ],
        [
            ChartKey(keyCode: 63, width: 1, role: .function), ChartKey(keyCode: 59, width: 1, role: .control),
            ChartKey(keyCode: 58, width: 1, role: .option), ChartKey(keyCode: 55, width: 1.25, role: .command),
            ChartKey(keyCode: 49, width: 5, role: .space), ChartKey(keyCode: 54, width: 1.25, role: .command),
            ChartKey(keyCode: 61, width: 1, role: .option),
            ChartKey(keyCode: 123, width: 0.75, role: .arrow("\u{25C0}")), ChartKey(keyCode: 126, width: 0.75, role: .arrow("\u{25B2}")),
            ChartKey(keyCode: 125, width: 0.75, role: .arrow("\u{25BC}")), ChartKey(keyCode: 124, width: 0.75, role: .arrow("\u{25B6}")),
        ],
    ]

    /// Width of every row in key units.
    static let unitsPerRow = 14.5

    /// The keys of the layout, in chart order.
    static var characterKeys: [ChartKey] {
        rows.flatMap { $0 }.filter { if case .character = $0.role { return true } else { return false } }
    }

    static let spaceKeyCode: UInt16 = 49
    static let returnKeyCodes: Set<UInt16> = [36, 76]
    static let tabKeyCode: UInt16 = 48
    static let deleteKeyCode: UInt16 = 51
    static let escapeKeyCode: UInt16 = 53
    /// Arrow keys, Home, End, Page Up and Page Down: the key keeps its own job.
    static let navigationKeyCodes: Set<UInt16> = [123, 124, 125, 126, 115, 119, 116, 121]

    /// The keys A to Z, which Caps Lock turns into capitals in English.
    static let letterKeyCodes: Set<UInt16> = Set(characterKeys.compactMap { key -> UInt16? in
        if case let .character(name, _) = key.role, name.hasPrefix("Key") { return key.keyCode }
        return nil
    })
}

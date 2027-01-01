// Rohingya Phonetic Keyboard for Mac (App Store edition): the key chart below the writing area.
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
import Cocoa

protocol KeyChartViewDelegate: AnyObject {
    /// A key of the chart was clicked. `shift` and `option` are the levels the chart showed at that moment.
    func keyChart(_ chart: KeyChartView, didClick key: ChartKey, shift: Bool, option: Bool)
}

/// Draws the keys of a Mac keyboard with the character each key types now, as the Keyboard Viewer of macOS does:
/// one character on each key, changing while Shift or Option is held. A key that types nothing at a level is blank.
/// The characters come from the engine itself, so the chart cannot differ from what is typed.
final class KeyChartView: NSView {
    weak var delegate: KeyChartViewDelegate?

    var language: TypingLanguage = .rohingya { didSet { needsDisplay = true } }

    /// Shift and Option as held on the Mac's keyboard.
    var heldShift = false { didSet { if heldShift != oldValue { needsDisplay = true } } }
    var heldOption = false { didSet { if heldOption != oldValue { needsDisplay = true } } }
    /// Shift and Option as clicked on the chart: they stay down for the next character.
    private(set) var latchedShift = false { didSet { needsDisplay = true } }
    private(set) var latchedOption = false { didSet { needsDisplay = true } }
    /// Caps Lock as set on the Mac's keyboard: capitals in English, nothing in Rohingya.
    var capsLock = false { didSet { if capsLock != oldValue { needsDisplay = true } } }
    /// Keys held down on the Mac's keyboard, shown darker.
    var pressedKeyCodes: Set<UInt16> = [] { didSet { if pressedKeyCodes != oldValue { needsDisplay = true } } }

    var shift: Bool { heldShift || latchedShift }
    var option: Bool { heldOption || latchedOption }

    private static let gap: CGFloat = 5
    private static let inset: CGFloat = 12
    private var clickedKeyCode: UInt16?

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { false }
    override var mouseDownCanMoveWindow: Bool { false }

    /// Shift and Option clicked on the chart are used up by the next character.
    func releaseClickedModifiers() {
        if latchedShift { latchedShift = false }
        if latchedOption { latchedOption = false }
    }

    // MARK: What a key shows

    /// The character a key types now, or nil when it types nothing.
    func character(for key: ChartKey) -> String? {
        guard case .character = key.role else { return nil }
        // The English level of the layout is its Option level.
        if language == .english {
            let capitals = capsLock && KeyTable.letterKeyCodes.contains(key.keyCode)
            return Engine.character(keyCode: key.keyCode, shift: shift || capitals, option: true)
        }
        return Engine.character(keyCode: key.keyCode, shift: shift, option: option)
    }

    private static func isCombiningMark(_ text: String) -> Bool {
        guard let scalar = text.unicodeScalars.first, text.unicodeScalars.count == 1 else { return false }
        return (0x10D22...0x10D27).contains(scalar.value)
    }

    // MARK: Geometry

    private func frames() -> [(key: ChartKey, frame: NSRect)] {
        let area = bounds.insetBy(dx: KeyChartView.inset, dy: KeyChartView.inset)
        let unit = area.width / CGFloat(KeyTable.unitsPerRow)
        let rowHeight = area.height / CGFloat(KeyTable.rows.count)
        var result: [(ChartKey, NSRect)] = []
        for (rowIndex, row) in KeyTable.rows.enumerated() {
            var x = area.minX
            for key in row {
                let width = CGFloat(key.width) * unit
                let cell = NSRect(x: x, y: area.minY + CGFloat(rowIndex) * rowHeight, width: width, height: rowHeight)
                result.append((key, cell.insetBy(dx: KeyChartView.gap / 2, dy: KeyChartView.gap / 2)))
                x += width
            }
        }
        return result
    }

    // MARK: Drawing

    private func isDown(_ key: ChartKey) -> Bool {
        if clickedKeyCode == key.keyCode || pressedKeyCodes.contains(key.keyCode) { return true }
        switch key.role {
        case .shift: return shift
        case .option: return option
        default: return false
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let keyFill = dark ? NSColor(white: 0.25, alpha: 1) : NSColor.white
        let functionFill = dark ? NSColor(white: 0.19, alpha: 1) : NSColor(white: 0.86, alpha: 1)
        let downFill = dark ? NSColor(white: 0.42, alpha: 1) : NSColor(white: 0.72, alpha: 1)
        let border = dark ? NSColor(white: 0.36, alpha: 1) : NSColor(white: 0.74, alpha: 1)
        let legendColor = NSColor.secondaryLabelColor
        let centre = NSMutableParagraphStyle()
        centre.alignment = .center

        for (key, frame) in frames() {
            let path = NSBezierPath(roundedRect: frame, xRadius: 6, yRadius: 6)
            let isCharacter: Bool
            if case .character = key.role { isCharacter = true } else { isCharacter = key.role == .space }
            (isDown(key) ? downFill : (isCharacter ? keyFill : functionFill)).setFill()
            path.fill()
            border.setStroke()
            path.lineWidth = 1
            path.stroke()

            switch key.role {
            case let .character(_, english):
                let typed = character(for: key)
                // A sign that the key types exactly as its English legend reads is shown once.
                let sameAsLegend = typed?.caseInsensitiveCompare(english) == .orderedSame
                if !sameAsLegend {
                    let legend = NSAttributedString(string: english, attributes: [
                        .font: NSFont.systemFont(ofSize: max(9, frame.height * 0.24)), .foregroundColor: legendColor,
                    ])
                    legend.draw(at: NSPoint(x: frame.minX + 5, y: frame.minY + 2))
                }
                guard let typed = typed else { continue }
                let size = frame.height * 0.46
                let font = NSFont(name: WritingView.fontName, size: size) ?? NSFont.systemFont(ofSize: size)
                // A mark is drawn on a no-break space, so that no dotted circle appears under it.
                let shown = KeyChartView.isCombiningMark(typed) ? "\u{00A0}" + typed : typed
                let glyph = NSAttributedString(string: shown, attributes: [
                    .font: font, .foregroundColor: NSColor.labelColor, .paragraphStyle: centre,
                ])
                let glyphSize = glyph.size()
                glyph.draw(in: NSRect(x: frame.minX, y: frame.midY - glyphSize.height / 2 + frame.height * 0.06,
                                      width: frame.width, height: glyphSize.height))
            default:
                guard let name = KeyChartView.name(of: key.role) else { continue }
                let label = NSAttributedString(string: name, attributes: [
                    .font: NSFont.systemFont(ofSize: max(9, frame.height * 0.24)), .foregroundColor: legendColor,
                    .paragraphStyle: centre,
                ])
                let labelSize = label.size()
                label.draw(in: NSRect(x: frame.minX, y: frame.midY - labelSize.height / 2,
                                      width: frame.width, height: labelSize.height))
            }
        }
    }

    /// The names printed on the keys of a Mac keyboard.
    private static func name(of role: KeyRole) -> String? {
        switch role {
        case .delete: return "delete"
        case .tab: return "tab"
        case .capsLock: return "caps lock"
        case .returnKey: return "return"
        case .shift: return "shift"
        case .function: return "fn"
        case .control: return "control"
        case .option: return "option"
        case .command: return "command"
        case let .arrow(symbol): return symbol
        case .space, .character: return nil
        }
    }

    // MARK: Clicks

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard let key = frames().first(where: { $0.frame.contains(point) })?.key else { return }
        clickedKeyCode = key.keyCode
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard let keyCode = clickedKeyCode else { return }
        clickedKeyCode = nil
        needsDisplay = true
        let point = convert(event.locationInWindow, from: nil)
        guard let key = frames().first(where: { $0.frame.contains(point) })?.key, key.keyCode == keyCode else { return }
        click(key)
    }

    /// The effect of one click on a key. Shift and Option stay down for the next character, as on a phone.
    func click(_ key: ChartKey) {
        switch key.role {
        case .shift:
            latchedShift.toggle()
        case .option:
            latchedOption.toggle()
        default:
            delegate?.keyChart(self, didClick: key, shift: shift, option: option)
            if case .character = key.role { releaseClickedModifiers() }
        }
    }

    // MARK: VoiceOver

    override func isAccessibilityElement() -> Bool { false }
    override func accessibilityRole() -> NSAccessibility.Role? { .group }
    override func accessibilityLabel() -> String? { "Key chart" }

    /// The elements are kept, so that VoiceOver holds on to the key it is on; they are made again for a new size.
    private var keyElements: [KeyElement] = []
    private var keyElementsSize = NSSize.zero

    override func accessibilityChildren() -> [Any]? {
        if keyElements.isEmpty || keyElementsSize != bounds.size {
            keyElements = frames().map { KeyElement(chart: self, key: $0.key, frame: $0.frame) }
            keyElementsSize = bounds.size
        }
        return keyElements
    }

    /// What VoiceOver says for a key: the name printed on it and the character it types now.
    func spokenName(of key: ChartKey) -> String {
        switch key.role {
        case let .character(_, english):
            guard let typed = character(for: key) else { return "\(english) key, types nothing" }
            return typed.caseInsensitiveCompare(english) == .orderedSame ? "\(english) key" : "\(english) key, types \(typed)"
        case .space:
            return "space bar"
        case .shift:
            return shift ? "shift, down" : "shift"
        case .option:
            return option ? "option, down" : "option"
        case .arrow:
            switch key.keyCode {
            case 123: return "left arrow"
            case 124: return "right arrow"
            case 126: return "up arrow"
            default: return "down arrow"
            }
        default:
            return KeyChartView.name(of: key.role) ?? "key"
        }
    }
}

/// One key of the chart for VoiceOver: a button that can be pressed.
private final class KeyElement: NSAccessibilityElement {
    private weak var chart: KeyChartView?
    private let key: ChartKey
    /// The key's place in the chart's own coordinates.
    private let frame: NSRect

    init(chart: KeyChartView, key: ChartKey, frame: NSRect) {
        self.chart = chart
        self.key = key
        self.frame = frame
        super.init()
        setAccessibilityParent(chart)
        setAccessibilityRole(.button)
    }

    override func accessibilityFrame() -> NSRect {
        guard let chart = chart else { return .zero }
        return NSAccessibility.screenRect(fromView: chart, rect: frame)
    }

    override func accessibilityLabel() -> String? { chart?.spokenName(of: key) }

    override func accessibilityPerformPress() -> Bool {
        guard let chart = chart else { return false }
        chart.click(key)
        return true
    }
}

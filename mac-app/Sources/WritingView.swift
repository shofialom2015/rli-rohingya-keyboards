// Rohingya Phonetic Keyboard for Mac (App Store edition): the writing area.
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
import Cocoa

/// The language the keys of the Mac type in the writing area.
enum TypingLanguage: Int {
    case rohingya = 0
    case english = 1
}

protocol WritingViewDelegate: AnyObject {
    /// The word suggestions for the text before the cursor changed.
    func writingView(_ view: WritingView, didUpdateSuggestions words: [String])
    /// Shift, Option or Caps Lock went down or up.
    func writingView(_ view: WritingView, didChangeModifiers flags: NSEvent.ModifierFlags)
    /// A key of the Mac's keyboard went down or up.
    func writingView(_ view: WritingView, key keyCode: UInt16, isDown: Bool)
}

/// A text view in which the keys of the Mac type Rohingya Script through the engine, with the same layout and the
/// same writing rules as the keyboard for the whole Mac. The text lives in memory only: it is never written to disk
/// and never sent anywhere.
final class WritingView: NSTextView {
    weak var writingDelegate: WritingViewDelegate?

    var language: TypingLanguage = .rohingya {
        didSet { updateSuggestions() }
    }

    static let fontName = "RLISans-Regular"
    static let defaultFontSize: CGFloat = 28
    static let fontSizeRange: ClosedRange<CGFloat> = 14...72

    var fontSize: CGFloat = WritingView.defaultFontSize {
        didSet { applyFont() }
    }

    /// Shown in grey while the writing area is empty.
    var emptyHint = "" {
        didSet { needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard isEmpty, !emptyHint.isEmpty else { return }
        let style = NSMutableParagraphStyle()
        style.alignment = .right
        let text = NSAttributedString(string: emptyHint, attributes: [
            .font: NSFont.systemFont(ofSize: 15), .foregroundColor: NSColor.placeholderTextColor, .paragraphStyle: style,
        ])
        let inset = textContainerInset
        text.draw(in: NSRect(x: inset.width + 8, y: inset.height + 6, width: bounds.width - 2 * inset.width - 16, height: 24))
    }

    override func didChangeText() {
        super.didChangeText()
        needsDisplay = true
    }

    /// Rohingya Script runs from right to left; the view is plain text in the RLI Sans font.
    func configure() {
        isRichText = false
        importsGraphics = false
        allowsUndo = true
        usesFontPanel = false
        usesFindBar = true
        isAutomaticQuoteSubstitutionEnabled = false
        isAutomaticDashSubstitutionEnabled = false
        isAutomaticTextReplacementEnabled = false
        isAutomaticSpellingCorrectionEnabled = false
        isContinuousSpellCheckingEnabled = false
        isGrammarCheckingEnabled = false
        isAutomaticLinkDetectionEnabled = false
        isAutomaticDataDetectionEnabled = false
        isAutomaticTextCompletionEnabled = false
        textContainerInset = NSSize(width: 18, height: 16)
        baseWritingDirection = .rightToLeft
        alignment = .right
        textColor = .textColor
        backgroundColor = .textBackgroundColor
        insertionPointColor = .controlAccentColor
        applyFont()
    }

    private func applyFont() {
        let size = min(max(fontSize, WritingView.fontSizeRange.lowerBound), WritingView.fontSizeRange.upperBound)
        font = NSFont(name: WritingView.fontName, size: size) ?? NSFont.systemFont(ofSize: size)
    }

    // MARK: Text before the cursor

    /// The text before the cursor (or before the selection), as far as the engine reads it.
    private var textBeforeCursor: String {
        let storage = string as NSString
        let cursor = min(selectedRange().location, storage.length)
        // Rohingya letters take two UTF-16 units each: step back far enough and start on a whole character.
        let start = max(0, cursor - Engine.contextLength * 2)
        var range = NSRange(location: start, length: cursor - start)
        if range.length > 0 {
            let whole = storage.rangeOfComposedCharacterSequences(for: range)
            if whole.location < range.location {
                // The first character was cut in half: leave it out.
                let first = storage.rangeOfComposedCharacterSequence(at: range.location)
                let next = first.location + first.length
                range = NSRange(location: next, length: max(0, cursor - next))
            }
        }
        return storage.substring(with: range)
    }

    // MARK: Typing

    /// Makes the edit the engine asked for. The selection, if any, is replaced.
    private func apply(_ outcome: KeyOutcome) {
        guard case let .edit(deleteUTF16, text) = outcome else { return }
        let selection = selectedRange()
        let delete = min(deleteUTF16, selection.location)
        let range = NSRange(location: selection.location - delete, length: delete + selection.length)
        insertText(text, replacementRange: range)
    }

    /// A key of the layout in the Rohingya language. Returns false when the key is not the engine's to handle.
    @discardableResult
    func typeKey(keyCode: UInt16, shift: Bool, option: Bool) -> Bool {
        let outcome = Engine.press(before: textBeforeCursor, keyCode: keyCode, shift: shift, option: option)
        if outcome == .passThrough { return false }
        apply(outcome)
        updateSuggestions()
        return true
    }

    /// Before Return or Tab: the word that ends there receives its automatic Sakin.
    func finishWord() {
        guard language == .rohingya else { return }
        apply(Engine.endOfLine(before: textBeforeCursor))
    }

    /// Puts a suggested word in place of the word being typed.
    func pick(_ word: String) {
        apply(Engine.pick(before: textBeforeCursor, word: word))
        updateSuggestions()
    }

    func updateSuggestions() {
        let words = language == .rohingya ? Engine.suggestions(before: textBeforeCursor, count: 3) : []
        writingDelegate?.writingView(self, didUpdateSuggestions: words)
    }

    override func keyDown(with event: NSEvent) {
        writingDelegate?.writingView(self, key: event.keyCode, isDown: true)
        let flags = event.modifierFlags
        // Shortcuts belong to macOS and the menus. In English the Mac's own keyboard types.
        guard language == .rohingya, !flags.contains(.command), !flags.contains(.control) else {
            super.keyDown(with: event)
            return
        }
        let keyCode = event.keyCode
        if KeyTable.returnKeyCodes.contains(keyCode) || keyCode == KeyTable.tabKeyCode {
            finishWord()
            super.keyDown(with: event)
            updateSuggestions()
            return
        }
        if keyCode == KeyTable.deleteKeyCode || KeyTable.navigationKeyCodes.contains(keyCode) {
            super.keyDown(with: event)
            updateSuggestions()
            return
        }
        if !typeKey(keyCode: keyCode, shift: flags.contains(.shift), option: flags.contains(.option)) {
            super.keyDown(with: event)
            updateSuggestions()
        }
    }

    override func keyUp(with event: NSEvent) {
        writingDelegate?.writingView(self, key: event.keyCode, isDown: false)
        super.keyUp(with: event)
    }

    override func flagsChanged(with event: NSEvent) {
        super.flagsChanged(with: event)
        writingDelegate?.writingView(self, didChangeModifiers: event.modifierFlags)
    }

    override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
        updateSuggestions()
    }

    override func paste(_ sender: Any?) {
        pasteAsPlainText(sender)
        updateSuggestions()
    }

    // MARK: Whole text

    var isEmpty: Bool { (string as NSString).length == 0 }

    func copyAll() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(string, forType: .string)
    }

    func clearAll() {
        let whole = NSRange(location: 0, length: (string as NSString).length)
        guard whole.length > 0 else { return }
        insertText("", replacementRange: whole)
        updateSuggestions()
    }
}

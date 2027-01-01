// Rohingya Phonetic Keyboard for Mac (App Store edition): the main window.
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
import Cocoa

/// Header, word suggestions, writing area and key chart.
final class MainWindowController: NSWindowController, NSWindowDelegate, NSTextViewDelegate, WritingViewDelegate,
    KeyChartViewDelegate {
    let writingView: WritingView
    let chart = KeyChartView()
    /// The text itself. The text view does not keep it alive, so the window does.
    private let storage = NSTextStorage()
    let scrollView = NSScrollView()
    private var copyButton: NSButton!
    private var shareButton: NSButton!
    /// Once suggestions have been shown, their row keeps its place, so that the text does not jump while typing.
    private var suggestionRowInUse = false
    private let languageControl = NSSegmentedControl(labels: ["Rohingya", "English"], trackingMode: .selectOne,
                                                     target: nil, action: nil)
    private let suggestionBar = NSStackView()
    /// The row of the suggestions, in the colour of the writing area, of which it is the top line.
    private let suggestionRow = NSBox()
    private let hint = NSTextField(labelWithString: "")
    private var chartSection = NSStackView()

    private static let frameName = "MainWindow"
    private static let chartVisibleKey = "KeyChartVisible"
    private static let fontSizeKey = "WritingFontSize"

    init() {
        // The text system is built by hand, so that the view is our own class.
        let layout = NSLayoutManager()
        storage.addLayoutManager(layout)
        let container = NSTextContainer(size: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        layout.addTextContainer(container)
        writingView = WritingView(frame: NSRect(x: 0, y: 0, width: 600, height: 300), textContainer: container)

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 960, height: 720),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.title = AppText.name
        window.minSize = NSSize(width: 720, height: 560)
        window.isReleasedWhenClosed = false
        // Nothing of the window's content is kept by macOS for the next start: the text stays in memory only.
        window.isRestorable = false
        super.init(window: window)
        window.delegate = self
        build()
        if !window.setFrameUsingName(MainWindowController.frameName) { window.center() }
        window.setFrameAutosaveName(MainWindowController.frameName)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    // MARK: Layout

    private func build() {
        guard let content = window?.contentView else { return }

        let header = HeaderView()
        // The band is dark green in both appearances: its controls are drawn for a dark background.
        header.appearance = NSAppearance(named: .darkAqua)
        let title = NSTextField(labelWithString: AppText.name)
        title.font = NSFont.systemFont(ofSize: 18, weight: .medium)
        title.textColor = .white
        languageControl.target = self
        languageControl.action = #selector(languageChosen(_:))
        languageControl.selectedSegment = TypingLanguage.rohingya.rawValue
        languageControl.toolTip = "The language the keys type: Command-1 for Rohingya, Command-2 for English."
        copyButton = PillButton(label: "Copy All", target: self, action: #selector(copyAll(_:)))
        copyButton.toolTip = "Copies the whole text, ready to paste into another program."
        shareButton = NSButton(title: "Share", target: self, action: #selector(share(_:)))
        shareButton.bezelStyle = .rounded
        let headerRow = NSStackView(views: [title, NSView(), languageControl, shareButton, copyButton])
        headerRow.orientation = .horizontal
        headerRow.alignment = .centerY
        headerRow.spacing = 12
        headerRow.edgeInsets = NSEdgeInsets(top: 0, left: 20, bottom: 0, right: 20)
        headerRow.setHuggingPriority(.defaultLow, for: .horizontal)

        suggestionBar.orientation = .horizontal
        suggestionBar.spacing = 10
        suggestionBar.userInterfaceLayoutDirection = .rightToLeft
        suggestionBar.edgeInsets = NSEdgeInsets(top: 0, left: 18, bottom: 0, right: 18)
        suggestionRow.boxType = .custom
        suggestionRow.borderWidth = 0
        suggestionRow.cornerRadius = 0
        suggestionRow.fillColor = .textBackgroundColor
        suggestionRow.contentViewMargins = .zero
        suggestionRow.addSubview(suggestionBar)

        writingView.configure()
        writingView.writingDelegate = self
        writingView.delegate = self
        writingView.minSize = NSSize(width: 0, height: 0)
        writingView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        writingView.isVerticallyResizable = true
        writingView.isHorizontallyResizable = false
        // The width is set by fitWritingView(), never by automatic resizing, which adds the change of the scroll
        // view's width to whatever width the text view had before and so can leave it wider than what is seen.
        writingView.autoresizingMask = []
        let savedSize = UserDefaults.standard.double(forKey: MainWindowController.fontSizeKey)
        if savedSize > 0 { writingView.fontSize = CGFloat(savedSize) }
        scrollView.documentView = writingView
        scrollView.hasVerticalScroller = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true
        scrollView.backgroundColor = .textBackgroundColor
        scrollView.hasHorizontalScroller = false
        scrollView.contentView.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(fitWritingView),
                                               name: NSView.frameDidChangeNotification, object: scrollView.contentView)

        chart.delegate = self
        hint.textColor = .secondaryLabelColor
        hint.font = NSFont.systemFont(ofSize: 11)
        hint.alignment = .center
        chartSection = NSStackView(views: [chart, hint])
        chartSection.orientation = .vertical
        chartSection.spacing = 2
        chartSection.edgeInsets = NSEdgeInsets(top: 4, left: 0, bottom: 10, right: 0)

        // A stack view gives the room of a hidden part (suggestions, key chart) to the writing area.
        let body = NSStackView(views: [suggestionRow, scrollView, chartSection])
        body.orientation = .vertical
        body.alignment = .centerX
        body.spacing = 0
        suggestionRow.isHidden = true
        for view in [header, headerRow, body, suggestionRow, suggestionBar, scrollView, chartSection, chart] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
        }
        content.addSubview(header)
        header.addSubview(headerRow)
        content.addSubview(body)

        // The chart is as wide as the window allows, but never makes the window grow: the window keeps its size.
        let chartWidth = chart.widthAnchor.constraint(equalTo: content.widthAnchor, constant: -16)
        chartWidth.priority = NSLayoutConstraint.Priority(490)
        scrollView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: content.topAnchor),
            header.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            header.heightAnchor.constraint(equalToConstant: 56),
            headerRow.topAnchor.constraint(equalTo: header.topAnchor),
            headerRow.bottomAnchor.constraint(equalTo: header.bottomAnchor),
            headerRow.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            headerRow.trailingAnchor.constraint(equalTo: header.trailingAnchor),

            body.topAnchor.constraint(equalTo: header.bottomAnchor),
            body.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            body.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            body.bottomAnchor.constraint(equalTo: content.bottomAnchor),

            suggestionRow.widthAnchor.constraint(equalTo: body.widthAnchor),
            suggestionRow.heightAnchor.constraint(equalToConstant: 40),
            suggestionBar.topAnchor.constraint(equalTo: suggestionRow.topAnchor),
            suggestionBar.bottomAnchor.constraint(equalTo: suggestionRow.bottomAnchor),
            suggestionBar.leadingAnchor.constraint(equalTo: suggestionRow.leadingAnchor),
            suggestionBar.trailingAnchor.constraint(equalTo: suggestionRow.trailingAnchor),
            scrollView.widthAnchor.constraint(equalTo: body.widthAnchor),
            scrollView.heightAnchor.constraint(greaterThanOrEqualToConstant: 140),
            chart.widthAnchor.constraint(lessThanOrEqualToConstant: 940),
            chartWidth,
            // Keys keep their usual shape at every window width.
            chart.heightAnchor.constraint(equalTo: chart.widthAnchor, multiplier: 0.3193, constant: 16.3),
        ])

        let visible = UserDefaults.standard.object(forKey: MainWindowController.chartVisibleKey) as? Bool ?? true
        setChartVisible(visible)
        refreshLanguage()
        refreshButtons()
        content.layoutSubtreeIfNeeded()
        fitWritingView()
        window?.initialFirstResponder = writingView
        window?.makeFirstResponder(writingView)
    }

    /// The writing area is exactly as wide as the part of it that is seen, so that lines wrap at the window's edge.
    @objc func fitWritingView() {
        let width = scrollView.contentSize.width
        guard width > 0, abs(writingView.frame.width - width) > 0.5 else { return }
        writingView.setFrameSize(NSSize(width: width, height: writingView.frame.height))
    }

    // MARK: Language

    var language: TypingLanguage {
        get { writingView.language }
        set {
            writingView.language = newValue
            chart.language = newValue
            languageControl.selectedSegment = newValue.rawValue
            refreshLanguage()
        }
    }

    private func refreshLanguage() {
        hint.stringValue = language == .rohingya
            ? "Hold Shift for the second characters and Option for English. A blank key types nothing."
            : "English: the keys type the US English layout. Hold Option for the special characters of this Mac."
        writingView.emptyHint = language == .rohingya
            ? "Type here. The keys of this Mac type Rohingya Script."
            : "Type here. The keys of this Mac type English."
    }

    @objc private func languageChosen(_ sender: NSSegmentedControl) {
        language = TypingLanguage(rawValue: sender.selectedSegment) ?? .rohingya
        window?.makeFirstResponder(writingView)
    }

    @objc func chooseRohingya(_ sender: Any?) { language = .rohingya }
    @objc func chooseEnglish(_ sender: Any?) { language = .english }

    // MARK: Actions

    @objc func copyAll(_ sender: Any?) {
        writingView.copyAll()
    }

    /// Copy All and Share need text to work on.
    private func refreshButtons() {
        copyButton.isEnabled = !writingView.isEmpty
        shareButton.isEnabled = !writingView.isEmpty
    }

    func textDidChange(_ notification: Notification) {
        refreshButtons()
    }

    // MARK: Closing

    /// The text is kept in memory only, so closing the window or quitting would lose it: the person is asked first.
    /// Returns true when there is nothing to lose or the person agrees.
    func mayDiscardText() -> Bool {
        if writingView.isEmpty { return true }
        let alert = NSAlert()
        alert.messageText = "Close and lose the text?"
        alert.informativeText = "The text is not saved anywhere. Copy it first if it is still needed."
        alert.addButton(withTitle: "Copy All and Close")
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Close Without Copying")
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            writingView.copyAll()
            return true
        case .alertThirdButtonReturn:
            return true
        default:
            return false
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard mayDiscardText() else { return false }
        // The application quits with its window: what was agreed to is not asked a second time.
        writingView.clearAll()
        return true
    }

    func windowWillClose(_ notification: Notification) {
        // The writing window is the application: with it closed, nothing is left to do, also while Help is open.
        NSApp.terminate(nil)
    }

    func windowDidBecomeKey(_ notification: Notification) {
        // Caps Lock may have been pressed while another program was in front.
        chart.capsLock = NSEvent.modifierFlags.contains(.capsLock)
    }

    @objc func clearAll(_ sender: Any?) {
        writingView.clearAll()
    }

    @objc func share(_ sender: Any?) {
        guard !writingView.isEmpty, let button = sender as? NSView else { return }
        NSSharingServicePicker(items: [writingView.string]).show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    @objc func toggleChart(_ sender: Any?) {
        setChartVisible(chartSection.isHidden)
    }

    var isChartVisible: Bool { !chartSection.isHidden }

    func setChartVisible(_ visible: Bool) {
        chartSection.isHidden = !visible
        UserDefaults.standard.set(visible, forKey: MainWindowController.chartVisibleKey)
    }

    @objc func makeTextBigger(_ sender: Any?) { setFontSize(writingView.fontSize + 2) }
    @objc func makeTextSmaller(_ sender: Any?) { setFontSize(writingView.fontSize - 2) }
    @objc func makeTextActualSize(_ sender: Any?) { setFontSize(WritingView.defaultFontSize) }

    private func setFontSize(_ size: CGFloat) {
        let range = WritingView.fontSizeRange
        writingView.fontSize = min(max(size, range.lowerBound), range.upperBound)
        UserDefaults.standard.set(Double(writingView.fontSize), forKey: MainWindowController.fontSizeKey)
    }

    // MARK: Word suggestions

    func writingView(_ view: WritingView, didUpdateSuggestions words: [String]) {
        suggestionBar.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for word in words {
            let button = NSButton(title: word, target: self, action: #selector(suggestionChosen(_:)))
            button.bezelStyle = .rounded
            button.font = NSFont(name: WritingView.fontName, size: 18) ?? NSFont.systemFont(ofSize: 16)
            suggestionBar.addArrangedSubview(button)
        }
        if !words.isEmpty { suggestionRowInUse = true }
        suggestionRow.isHidden = !(suggestionRowInUse && language == .rohingya)
    }

    /// The suggestions on offer at the moment, first choice first.
    var shownSuggestions: [String] {
        suggestionBar.arrangedSubviews.compactMap { ($0 as? NSButton)?.title }
    }

    @objc private func suggestionChosen(_ sender: NSButton) {
        writingView.pick(sender.title)
        window?.makeFirstResponder(writingView)
    }

    // MARK: Keys

    func writingView(_ view: WritingView, didChangeModifiers flags: NSEvent.ModifierFlags) {
        chart.heldShift = flags.contains(.shift)
        chart.heldOption = flags.contains(.option)
        chart.capsLock = flags.contains(.capsLock)
        // macOS reports no release of a key that is let go while Command is down.
        if flags.contains(.command) { chart.pressedKeyCodes = [] }
    }

    func clickedModifiers(for view: WritingView) -> (shift: Bool, option: Bool) {
        (chart.latchedShift, chart.latchedOption)
    }

    func writingViewDidUseClickedModifiers(_ view: WritingView) {
        chart.releaseClickedModifiers()
    }

    func writingView(_ view: WritingView, key keyCode: UInt16, isDown: Bool) {
        if isDown {
            chart.pressedKeyCodes.insert(keyCode)
        } else {
            chart.pressedKeyCodes.remove(keyCode)
        }
    }

    func keyChart(_ chart: KeyChartView, didClick key: ChartKey, shift: Bool, option: Bool) {
        window?.makeFirstResponder(writingView)
        switch key.role {
        case .character, .space:
            if language == .rohingya {
                writingView.typeKey(keyCode: key.keyCode, shift: shift, option: option)
            } else if key.role == .space {
                writingView.insertText(" ", replacementRange: writingView.selectedRange())
            } else if let text = chart.character(for: key) {
                // English: exactly the character the chart shows, capitals of Caps Lock included.
                writingView.insertText(text, replacementRange: writingView.selectedRange())
            }
        case .delete:
            writingView.deleteBackward(nil)
        case .returnKey:
            writingView.finishWord()
            writingView.insertNewline(nil)
        case .tab:
            writingView.finishWord()
            writingView.insertTab(nil)
        case let .arrow(symbol):
            switch symbol {
            case "\u{25C0}": writingView.moveLeft(nil)
            case "\u{25B6}": writingView.moveRight(nil)
            case "\u{25B2}": writingView.moveUp(nil)
            default: writingView.moveDown(nil)
            }
        case .shift, .option, .capsLock, .function, .control, .command:
            break
        }
    }

    func windowDidResignKey(_ notification: Notification) {
        // A modifier released while another window is in front is never reported: start clean.
        chart.heldShift = false
        chart.heldOption = false
        chart.pressedKeyCodes = []
    }
}

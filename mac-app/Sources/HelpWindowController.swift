// Rohingya Phonetic Keyboard for Mac (App Store edition): the Help window.
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
import Cocoa

/// Help in one window: how to type, how to use the text elsewhere, the keyboard for every program, and privacy.
final class HelpWindowController: NSWindowController {
    private static let sections: [(heading: String, paragraphs: [String])] = [
        ("Typing", [
            "In the writing area, the keys of this Mac type Rohingya Script with the Rohingya Phonetic layout, the same layout as on every other edition of the keyboard. Rohingya Script is written from right to left.",
            "Hold Shift for the second character of a key. A key with no second character is blank on the key chart and enters nothing.",
            "Hold Option for the English character of a key. To type English for longer, choose English in the header or press Command-2; Command-1 returns to Rohingya.",
            "Sakin is added automatically at the end of a word where it is required, as soon as the space bar, a punctuation mark, Return or Tab is pressed. Sakin can also be entered by hand with Shift and S.",
            "The key chart shows the character that each key types at the moment. It changes while Shift or Option is held. A key of the chart can also be clicked.",
        ]),
        ("Using the text in other programs", [
            "Copy All copies the whole text. Paste it into any program with Command-V. Share sends the text to Mail, Messages, Notes and the other services of this Mac.",
        ]),
        ("Typing in every program on this Mac", [
            "To type Rohingya Script directly in every program, the keyboard is also provided as a separate installer for macOS on the website of the publisher. It is free of charge, signed by the publisher and notarised by Apple, and it uses the same layout and the same writing rules.",
        ]),
        ("Privacy", [
            "Text typed in this application is kept in the memory of the application only. It is never stored and never transmitted. The Mac edition has no network access, collects no data, and contains no advertising and no tracking.",
            "The application remembers three settings on this Mac: the size of the text, whether the key chart is shown, and the position of its window. Because the text is not stored, the application asks before it closes while text is still in the writing area.",
        ]),
    ]

    init() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 620, height: 640),
                              styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        window.title = "\(AppText.name) Help"
        window.minSize = NSSize(width: 460, height: 360)
        window.isReleasedWhenClosed = false
        super.init(window: window)
        build()
        window.center()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private static func text() -> NSAttributedString {
        let result = NSMutableAttributedString()
        let heading = NSMutableParagraphStyle()
        heading.paragraphSpacingBefore = 14
        heading.paragraphSpacing = 6
        let body = NSMutableParagraphStyle()
        body.paragraphSpacing = 8
        body.lineSpacing = 2
        for section in sections {
            result.append(NSAttributedString(string: section.heading + "\n", attributes: [
                .font: NSFont.systemFont(ofSize: 17, weight: .medium), .foregroundColor: NSColor.labelColor,
                .paragraphStyle: heading,
            ]))
            for paragraph in section.paragraphs {
                result.append(NSAttributedString(string: paragraph + "\n", attributes: [
                    .font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.labelColor, .paragraphStyle: body,
                ]))
            }
        }
        return result
    }

    private func build() {
        guard let content = window?.contentView else { return }
        let scroll = NSTextView.scrollableTextView()
        if let view = scroll.documentView as? NSTextView {
            view.isEditable = false
            view.isSelectable = true
            view.drawsBackground = false
            view.textContainerInset = NSSize(width: 18, height: 10)
            view.textStorage?.setAttributedString(HelpWindowController.text())
        }
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        let button = PillButton(label: "Open the Download Page", target: self, action: #selector(openInstallerPage(_:)))
        button.toolTip = "Opens www.shofialom.com in the web browser."
        let note = NSTextField(labelWithString: "The installer for every program on this Mac: www.shofialom.com")
        note.font = NSFont.systemFont(ofSize: 11)
        note.textColor = .secondaryLabelColor
        note.lineBreakMode = .byTruncatingTail
        note.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let footer = NSStackView(views: [note, NSView(), button])
        footer.orientation = .horizontal
        footer.alignment = .centerY
        footer.edgeInsets = NSEdgeInsets(top: 10, left: 18, bottom: 14, right: 18)
        for view in [scroll, footer] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(view)
        }
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: content.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: footer.topAnchor),
            footer.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            footer.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            footer.bottomAnchor.constraint(equalTo: content.bottomAnchor),
        ])
    }

    @objc func openInstallerPage(_ sender: Any?) {
        NSWorkspace.shared.open(Links.macInstaller)
    }
}

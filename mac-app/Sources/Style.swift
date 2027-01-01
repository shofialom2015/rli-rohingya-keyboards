// Rohingya Phonetic Keyboard for Mac (App Store edition): colours, links and fixed texts.
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
import Cocoa

enum Style {
    /// Signature green of the header.
    static let green = NSColor(srgbRed: 0x0B / 255, green: 0x66 / 255, blue: 0x23 / 255, alpha: 1)
    /// Rich gold of the main button. Its words are black.
    static let gold = NSColor(srgbRed: 0xD4 / 255, green: 0xAF / 255, blue: 0x37 / 255, alpha: 1)
}

enum Links {
    /// The signed installer of the keyboard for every program on the Mac.
    static let macInstaller = URL(string: "https://www.shofialom.com/rli-rohingya-phonetic-keyboard/#mac")!
    static let publisher = URL(string: "https://www.shofialom.com")!
    static let institute = URL(string: "https://www.rohingyalanguageinstitute.org")!
}

enum AppText {
    static let name = "Rohingya Phonetic Keyboard"
    static let credit = "Designed, developed, and built by Shofi Alom"
    static let titles = "Founder of the Rohingya Language Institute | Senior Electrical Engineering Student, "
        + "Western Michigan University | Software Developer | Rohingya Linguist and Advocate"
    static let publisher = "Published by Shofi Alom"
    static let wordList = "The suggestion word list was compiled by Shofi Alom in collaboration with the Rohingya "
        + "National Education Board (RNEB), of which he has been a senior member for seven years."
    static let websites = "www.shofialom.com  ·  www.rohingyalanguageinstitute.org"

    static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? ""
        let build = info?["CFBundleVersion"] as? String ?? ""
        return build.isEmpty ? short : "\(short) (build \(build))"
    }

    static var copyright: String {
        Bundle.main.infoDictionary?["NSHumanReadableCopyright"] as? String ?? ""
    }
}

/// The gold button with rounded ends.
final class PillButton: NSButton {
    convenience init(label: String, target: AnyObject?, action: Selector?) {
        self.init(frame: .zero)
        title = label
        self.target = target
        self.action = action
        isBordered = false
        font = NSFont.systemFont(ofSize: 13, weight: .medium)
        translatesAutoresizingMaskIntoConstraints = false
        setContentHuggingPriority(.required, for: .horizontal)
    }

    override var intrinsicContentSize: NSSize {
        let text = (title as NSString).size(withAttributes: [.font: font ?? NSFont.systemFont(ofSize: 13)])
        return NSSize(width: ceil(text.width) + 32, height: 28)
    }

    override func draw(_ dirtyRect: NSRect) {
        let radius = bounds.height / 2
        let fill = isHighlighted ? Style.gold.blended(withFraction: 0.18, of: .black) ?? Style.gold : Style.gold
        (isEnabled ? fill : Style.gold.withAlphaComponent(0.45)).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill()
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font ?? NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.black.withAlphaComponent(isEnabled ? 1 : 0.5),
        ]
        let size = (title as NSString).size(withAttributes: attributes)
        (title as NSString).draw(at: NSPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2),
                                 withAttributes: attributes)
    }
}

/// The green band at the top of the window.
final class HeaderView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        Style.green.setFill()
        bounds.fill()
    }
}

// Rohingya Phonetic Keyboard for Mac (App Store edition): application start, menus and windows.
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
import Cocoa

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    private(set) var main: MainWindowController!
    private lazy var help = HelpWindowController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = buildMenu()
        main = MainWindowController()
        main.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
        #if TESTING
        // Only the build made for the automatic checks carries them; the App Store build does not.
        let arguments = CommandLine.arguments
        if arguments.contains("--selftest") {
            exit(SelfTest.run(main) ? 0 : 1)
        }
        if let index = arguments.firstIndex(of: "--pictures"), index + 1 < arguments.count {
            Pictures.make(main: main, help: help, folderName: arguments[index + 1])
            exit(0)
        }
        #endif
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        main.mayDiscardText() ? .terminateNow : .terminateCancel
    }

    // MARK: Menus

    private func item(_ title: String, _ action: Selector?, _ key: String = "", _ modifiers: NSEvent.ModifierFlags = .command,
                      target: AnyObject? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        item.target = target
        return item
    }

    private func menu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let menu = NSMenu(title: title)
        items.forEach { menu.addItem($0) }
        let holder = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        holder.submenu = menu
        return holder
    }

    private func buildMenu() -> NSMenu {
        let bar = NSMenu()
        bar.addItem(menu(AppText.name, [
            item("About \(AppText.name)", #selector(showAbout(_:)), target: self),
            .separator(),
            item("Hide \(AppText.name)", #selector(NSApplication.hide(_:)), "h"),
            item("Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]),
            item("Show All", #selector(NSApplication.unhideAllApplications(_:))),
            .separator(),
            item("Quit \(AppText.name)", #selector(NSApplication.terminate(_:)), "q"),
        ]))
        bar.addItem(menu("File", [
            item("Close Window", #selector(NSWindow.performClose(_:)), "w"),
        ]))
        bar.addItem(menu("Edit", [
            item("Undo", Selector(("undo:")), "z"),
            item("Redo", Selector(("redo:")), "z", [.command, .shift]),
            .separator(),
            item("Cut", #selector(NSText.cut(_:)), "x"),
            item("Copy", #selector(NSText.copy(_:)), "c"),
            item("Paste", #selector(NSText.paste(_:)), "v"),
            item("Delete", #selector(NSText.delete(_:))),
            item("Select All", #selector(NSText.selectAll(_:)), "a"),
            .separator(),
            item("Copy All Text", #selector(copyAll(_:)), "c", [.command, .shift], target: self),
            item("Clear All Text", #selector(clearAll(_:)), target: self),
        ]))
        bar.addItem(menu("Typing", [
            item("Rohingya", #selector(chooseRohingya(_:)), "1", target: self),
            item("English", #selector(chooseEnglish(_:)), "2", target: self),
        ]))
        bar.addItem(menu("View", [
            item("Show Key Chart", #selector(toggleChart(_:)), "k", target: self),
            .separator(),
            item("Bigger Text", #selector(biggerText(_:)), "+", target: self),
            item("Smaller Text", #selector(smallerText(_:)), "-", target: self),
            item("Actual Size", #selector(actualSize(_:)), "0", target: self),
            .separator(),
            item("Enter Full Screen", #selector(NSWindow.toggleFullScreen(_:)), "f", [.command, .control]),
        ]))
        let window = menu("Window", [
            item("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"),
            item("Zoom", #selector(NSWindow.performZoom(_:))),
        ])
        bar.addItem(window)
        NSApp.windowsMenu = window.submenu
        let helpMenu = menu("Help", [
            item("\(AppText.name) Help", #selector(showHelp(_:)), "?", target: self),
            item("Typing in Every Program on This Mac", #selector(openInstallerPage(_:)), target: self),
            .separator(),
            item("Website of Shofi Alom", #selector(openPublisherSite(_:)), target: self),
            item("Website of the Rohingya Language Institute", #selector(openInstituteSite(_:)), target: self),
        ])
        bar.addItem(helpMenu)
        NSApp.helpMenu = helpMenu.submenu
        return bar
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(chooseRohingya(_:)):
            menuItem.state = main.language == .rohingya ? .on : .off
        case #selector(chooseEnglish(_:)):
            menuItem.state = main.language == .english ? .on : .off
        case #selector(toggleChart(_:)):
            menuItem.title = main.isChartVisible ? "Hide Key Chart" : "Show Key Chart"
        case #selector(copyAll(_:)), #selector(clearAll(_:)):
            return !main.writingView.isEmpty
        default:
            break
        }
        return true
    }

    // MARK: Actions

    @objc private func copyAll(_ sender: Any?) { main.copyAll(sender) }
    @objc private func clearAll(_ sender: Any?) { main.clearAll(sender) }
    @objc private func chooseRohingya(_ sender: Any?) { main.chooseRohingya(sender) }
    @objc private func chooseEnglish(_ sender: Any?) { main.chooseEnglish(sender) }
    @objc private func toggleChart(_ sender: Any?) { main.toggleChart(sender) }
    @objc private func biggerText(_ sender: Any?) { main.makeTextBigger(sender) }
    @objc private func smallerText(_ sender: Any?) { main.makeTextSmaller(sender) }
    @objc private func actualSize(_ sender: Any?) { main.makeTextActualSize(sender) }
    @objc private func showHelp(_ sender: Any?) { help.showWindow(sender) }
    @objc private func openInstallerPage(_ sender: Any?) { NSWorkspace.shared.open(Links.macInstaller) }
    @objc private func openPublisherSite(_ sender: Any?) { NSWorkspace.shared.open(Links.publisher) }
    @objc private func openInstituteSite(_ sender: Any?) { NSWorkspace.shared.open(Links.institute) }

    @objc func showAbout(_ sender: Any?) {
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: AppText.name,
            .credits: AppDelegate.credits(),
        ])
    }

    static func credits() -> NSAttributedString {
        let centre = NSMutableParagraphStyle()
        centre.alignment = .center
        centre.paragraphSpacing = 6
        let lines = [
            AppText.credit, AppText.titles, AppText.publisher, AppText.websites, AppText.wordList,
            "The font RLI Sans is licensed under the SIL Open Font License, Version 1.1.",
        ]
        return NSAttributedString(string: lines.joined(separator: "\n"), attributes: [
            .font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.labelColor, .paragraphStyle: centre,
        ])
    }
}

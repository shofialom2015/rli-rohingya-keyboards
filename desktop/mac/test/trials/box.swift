// A window with a one-line box (as a search box: Return sends it) and a page of text. Selects an enabled plain layout,
// types S A D Return in both and prints what each holds, so the Sakin at Return can be judged in both kinds of field.
// Usage: box <bundle id of the layout>
import Carbon
import Cocoa

func codePoints(_ s: String) -> String { return s.isEmpty ? "(empty)" : s.unicodeScalars.map { String(format: "%04X", $0.value) }.joined(separator: " ") }
func press(_ code: CGKeyCode) {
    for down in [true, false] {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)
        event?.flags = []; event?.post(tap: .cghidEventTap)
        RunLoop.current.run(until: Date().addingTimeInterval(0.15))
    }
}
final class Box: NSObject, NSApplicationDelegate {
    let window = NSWindow(contentRect: NSRect(x: 200, y: 200, width: 500, height: 300), styleMask: [.titled], backing: .buffered, defer: false)
    let line = NSTextField(frame: NSRect(x: 20, y: 250, width: 460, height: 28))
    let page = NSTextView(frame: NSRect(x: 20, y: 20, width: 460, height: 200))
    var sent = 0
    @objc func send() { sent += 1 }
    func applicationDidFinishLaunching(_ n: Notification) {
        window.contentView?.addSubview(line); window.contentView?.addSubview(page)
        line.target = self; line.action = #selector(send)
        window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.type() }
    }
    func type() {
        let filter = [kTISPropertyBundleID as String: CommandLine.arguments[1]] as CFDictionary
        let list = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource] ?? []
        print("  box: layouts on \(list.count)  select \(list.first.map { TISSelectInputSource($0) } ?? -1)  active \(NSApp.isActive)")
        window.makeFirstResponder(line)
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        for c: CGKeyCode in [1, 0, 2, 36] { press(c) }
        print("  box: one-line box \(codePoints(line.stringValue))  sent \(sent) time(s)")
        window.makeFirstResponder(page)
        for c: CGKeyCode in [1, 0, 2, 36, 1, 0, 2, 51, 2, 49] { press(c) }
        print("  box: page of text \(codePoints(page.string))")
        NSApp.terminate(nil)
    }
}
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let box = Box(); app.delegate = box
app.run()

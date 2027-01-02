// Presses keys in the front window of TextEdit with one keyboard selected, then saves the document.
// Usage: type-keys <input source id | layout:<bundle id of a plain layout>> [key codes, default 0 1 2 3 = A S D F]
// Prints the keyboard macOS reports as current before and after the keys, so the log shows whether it stayed selected.
import Carbon
import Cocoa

func text(_ source: TISInputSource, _ key: CFString) -> String {
    guard let p = TISGetInputSourceProperty(source, key) else { return "" }
    return Unmanaged<CFString>.fromOpaque(p).takeUnretainedValue() as String
}
func current() -> String {
    return text(TISCopyCurrentKeyboardInputSource().takeRetainedValue(), kTISPropertyInputSourceID)
}
func press(_ code: CGKeyCode, command: Bool = false) {
    for down in [true, false] {
        guard let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down) else { continue }
        event.flags = command ? .maskCommand : []
        event.post(tap: .cghidEventTap)
        usleep(120_000)
    }
}

/// What the keyboard focus is on, and the text in it, read through the accessibility interface.
func focus() -> (role: String, text: String) {
    guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.TextEdit").first else { return ("no TextEdit", "") }
    let element = AXUIElementCreateApplication(app.processIdentifier)
    AXUIElementSetMessagingTimeout(element, 3)
    var focused: CFTypeRef?
    let state = AXUIElementCopyAttributeValue(element, kAXFocusedUIElementAttribute as CFString, &focused)
    guard state == .success, let target = focused else { return ("none (\(state.rawValue))", "") }
    var role: CFTypeRef?, value: CFTypeRef?
    AXUIElementCopyAttributeValue(target as! AXUIElement, kAXRoleAttribute as CFString, &role)
    AXUIElementCopyAttributeValue(target as! AXUIElement, kAXValueAttribute as CFString, &value)
    return (role as? String ?? "?", value as? String ?? "")
}
func codePoints(_ s: String) -> String {
    return s.unicodeScalars.map { String(format: "U+%04X", $0.value) }.joined(separator: " ")
}

guard CommandLine.arguments.count >= 2 else { print("usage: type-keys <input source id> [key codes]"); exit(2) }
let wanted = CommandLine.arguments[1]
let codes = CommandLine.arguments.dropFirst(2).compactMap { CGKeyCode($0) }
// macOS names a plain layout "<bundle id>.keylayout.<name>", so a layout is looked up by its bundle id.
let filter = (wanted.hasPrefix("layout:")
    ? [kTISPropertyBundleID as String: String(wanted.dropFirst(7))]
    : [kTISPropertyInputSourceID as String: wanted]) as CFDictionary
guard let source = (TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource])?.first else {
    print("not listed by macOS: \(wanted)"); exit(3)
}
if CommandLine.arguments.contains("--select-only") { print("select: \(TISSelectInputSource(source))"); sleep(1); exit(0) }
if let app = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.TextEdit").first {
    app.activate(options: [.activateAllWindows])
} else { print("TextEdit is not running"); exit(4) }
sleep(2)
print("front app: \(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "none")")
for _ in 0..<15 where focus().role != "AXTextArea" { sleep(1) }   // the empty document must have the focus
print("accessibility allowed: \(AXIsProcessTrusted())  focus: \(focus().role)")
// A typing mode can be selected only while the keyboard program it belongs to is switched on.
func isOn(_ s: TISInputSource) -> Bool {
    guard let p = TISGetInputSourceProperty(s, kTISPropertyInputSourceIsEnabled) else { return false }
    return CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(p).takeUnretainedValue())
}
let bundle = text(source, kTISPropertyBundleID)
let family = [kTISPropertyBundleID as String: bundle] as CFDictionary
for member in (TISCreateInputSourceList(family, true)?.takeRetainedValue() as? [TISInputSource]) ?? [] {
    let asked = isOn(member) ? noErr : TISEnableInputSource(member)
    print("\(text(member, kTISPropertyInputSourceID)) on: \(isOn(member)) (request: \(asked))")
}
print("select: \(TISSelectInputSource(source))")
// macOS starts the keyboard program itself once it is selected. Measured here, in three steps of 20 seconds:
// 1. it is only selected; 2. the person leaves the app and comes back; 3. the program is started like any other app.
let isProgram = text(source, kTISPropertyInputSourceType) != (kTISTypeKeyboardLayout as String)
func activate(_ bundleID: String) {
    NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first?.activate(options: [.activateAllWindows])
}
func programStarts(within seconds: Double) -> Double? {
    let begin = Date()
    while Date().timeIntervalSince(begin) < seconds {
        if !NSRunningApplication.runningApplications(withBundleIdentifier: bundle).isEmpty { return Date().timeIntervalSince(begin) }
        RunLoop.current.run(until: Date().addingTimeInterval(0.25))
    }
    return nil
}
if isProgram {
    if let t = programStarts(within: 20) {
        print(String(format: "keyboard program: started by macOS, %.1f s after it was selected", t))
    } else {
        activate("com.apple.finder"); sleep(2); activate("com.apple.TextEdit")
        if let t = programStarts(within: 20) {
            print(String(format: "keyboard program: started only after leaving the app and coming back, %.1f s", t))
        } else {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) {
                NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { _, error in
                    print("started like an app: \(error.map { "\($0)" } ?? "ok")")
                }
            }
            print("keyboard program: NOT started by macOS; started by the test: \(programStarts(within: 20) != nil)")
            activate("com.apple.TextEdit")
        }
    }
}
sleep(3)
print("current before the keys: \(current())")
for code in (codes.isEmpty ? [0, 1, 2, 3] : codes) { press(code) }   // by position
sleep(1)
print("current after the keys: \(current())")
print("text in the window: \(codePoints(focus().text))")
press(1, command: true)                               // Command+S
sleep(2)

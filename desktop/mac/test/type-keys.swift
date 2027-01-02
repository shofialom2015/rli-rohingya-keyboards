// Types four keys (A S D F) into the front window of TextEdit with one keyboard selected, then saves the document.
// Usage: type-keys <input source id>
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

guard CommandLine.arguments.count == 2 else { print("usage: type-keys <input source id>"); exit(2) }
let wanted = CommandLine.arguments[1]
let filter = [kTISPropertyInputSourceID as String: wanted] as CFDictionary
guard let source = (TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource])?.first else {
    print("not listed by macOS: \(wanted)"); exit(3)
}
if let app = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.TextEdit").first {
    app.activate(options: [.activateAllWindows])
} else { print("TextEdit is not running"); exit(4) }
sleep(2)
print("front app: \(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "none")")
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
// macOS starts the keyboard program when it is first selected. How long that takes is measured here: the keys are
// pressed once the program runs, or after 150 seconds without it.
let selected = Date()
var started = false
while Date().timeIntervalSince(selected) < 150 {
    if !NSRunningApplication.runningApplications(withBundleIdentifier: bundle).isEmpty { started = true; break }
    usleep(500_000)
}
print(String(format: "keyboard program %@ %.1f s after it was selected", started ? "running" : "NOT running", Date().timeIntervalSince(selected)))
sleep(3)
print("current before the keys: \(current())")
for code: CGKeyCode in [0, 1, 2, 3] { press(code) }   // A S D F by position
sleep(1)
print("current after the keys: \(current())")
press(1, command: true)                               // Command+S
sleep(2)

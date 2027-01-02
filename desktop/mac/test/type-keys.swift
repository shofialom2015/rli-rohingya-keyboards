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
print("enable: \(TISEnableInputSource(source))  select: \(TISSelectInputSource(source))")
sleep(4)
print("current before the keys: \(current())")
for code: CGKeyCode in [0, 1, 2, 3] { press(code) }   // A S D F by position
sleep(1)
print("current after the keys: \(current())")
press(1, command: true)                               // Command+S
sleep(2)

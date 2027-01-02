// One typing trial in a fresh TextEdit document: selects an input source, presses keys, reads the text after each key.
// Usage: trial <id:<input source id> | layout:<bundle id>#<n>> [--leave] [--wait <s>] <key codes...>
//        trial --list        trial --select <input source id>
// --leave: after selecting, Finder is brought forward and then TextEdit again, as when a person switches apps.
import Carbon
import Cocoa

func text(_ s: TISInputSource, _ k: CFString) -> String {
    guard let p = TISGetInputSourceProperty(s, k) else { return "" }
    return Unmanaged<CFString>.fromOpaque(p).takeUnretainedValue() as String
}
func flag(_ s: TISInputSource, _ k: CFString) -> Bool {
    guard let p = TISGetInputSourceProperty(s, k) else { return false }
    return CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(p).takeUnretainedValue())
}
func sources(_ key: CFString, _ value: String) -> [TISInputSource] {
    return (TISCreateInputSourceList([key as String: value] as CFDictionary, true)?.takeRetainedValue() as? [TISInputSource]) ?? []
}
func current() -> String { return text(TISCopyCurrentKeyboardInputSource().takeRetainedValue(), kTISPropertyInputSourceID) }
func app(_ id: String) -> NSRunningApplication? { return NSRunningApplication.runningApplications(withBundleIdentifier: id).first }
func pause(_ s: Double) { RunLoop.current.run(until: Date().addingTimeInterval(s)) }
func codePoints(_ s: String) -> String { return s.isEmpty ? "(empty)" : s.unicodeScalars.map { String(format: "%04X", $0.value) }.joined(separator: " ") }
func window() -> (role: String, text: String) {
    guard let e = app("com.apple.TextEdit") else { return ("no TextEdit", "") }
    let element = AXUIElementCreateApplication(e.processIdentifier)
    AXUIElementSetMessagingTimeout(element, 3)
    var focused, role, value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, kAXFocusedUIElementAttribute as CFString, &focused) == .success, let t = focused else { return ("none", "") }
    AXUIElementCopyAttributeValue(t as! AXUIElement, kAXRoleAttribute as CFString, &role)
    AXUIElementCopyAttributeValue(t as! AXUIElement, kAXValueAttribute as CFString, &value)
    return (role as? String ?? "?", value as? String ?? "")
}
func press(_ code: CGKeyCode) {
    for down in [true, false] {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)
        event?.flags = []
        event?.post(tap: .cghidEventTap)
        pause(0.1)
    }
}

var args = Array(CommandLine.arguments.dropFirst())
if args.first == "--list" {
    let all = (TISCreateInputSourceList(nil, true)?.takeRetainedValue() as? [TISInputSource]) ?? []
    for s in all where text(s, kTISPropertyInputSourceID).lowercased().contains("rohingya") {
        print("\(text(s, kTISPropertyInputSourceID)) | \(text(s, kTISPropertyInputSourceType)) | on \(flag(s, kTISPropertyInputSourceIsEnabled)) | selectable \(flag(s, kTISPropertyInputSourceIsSelectCapable))")
    }
    exit(0)
}
if args.first == "--select" {
    for s in sources(kTISPropertyInputSourceID, args[1]) { _ = TISSelectInputSource(s) }
    pause(1); exit(0)
}
let spec = args.removeFirst()
let leave = args.contains("--leave"); args.removeAll { $0 == "--leave" }
let codes = args.compactMap { CGKeyCode($0) }
var list: [TISInputSource] = []
if spec.hasPrefix("layout:") {
    let parts = spec.dropFirst(7).split(separator: "#").map(String.init)
    let all = sources(kTISPropertyBundleID, parts[0])
    let n = Int(parts[1]) ?? 0
    if n < all.count { list = [all[n]] }
} else { list = sources(kTISPropertyInputSourceID, String(spec.dropFirst(3))) }
guard let source = list.first else { print("  RESULT not listed"); exit(3) }
for _ in 0..<20 where window().role != "AXTextArea" { pause(1) }
app("com.apple.TextEdit")?.activate(options: [.activateAllWindows]); pause(1)
let bundle = text(source, kTISPropertyBundleID)
if text(source, kTISPropertyInputSourceType) != (kTISTypeKeyboardLayout as String) {
    for member in sources(kTISPropertyBundleID, bundle) where !flag(member, kTISPropertyInputSourceIsEnabled) { _ = TISEnableInputSource(member) }
}
let enable = flag(source, kTISPropertyInputSourceIsEnabled) ? 0 : TISEnableInputSource(source)
let select = TISSelectInputSource(source)
pause(3)
if leave { app("com.apple.finder")?.activate(options: []); pause(2); app("com.apple.TextEdit")?.activate(options: [.activateAllWindows]); pause(3) }
print("  \(text(source, kTISPropertyInputSourceID)) enable \(enable) select \(select) current \(current()) program running \(app(bundle) != nil) front \(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "-")")
var steps: [String] = []
for c in codes { press(c); pause(0.4); steps.append(codePoints(window().text)) }
print("  after each key: \(steps.joined(separator: " | "))")
print("  RESULT \(steps.last ?? "-")")

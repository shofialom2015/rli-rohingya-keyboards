// One typing trial in a fresh TextEdit document: selects an input source, presses keys, reads the text after each key.
// Usage: trial <id:<input source id> | layout:<bundle id>#<n>> [--leave] [--wait <s>] <key codes...>
//        trial --list        trial --select <input source id>
//        trial --enable <input source id>   asks macOS to switch an input source on
//        trial --picked <n> <key codes...>  clicks the keyboard menu and its n-th "Rohingya Phonetic" entry with the
//                                           mouse, as a person does, then types at once
//        trial --windows [--press <button>] reads every open window; presses the named button as a person would
//        trial --password-mode <seconds>    keeps macOS in password mode (secure input)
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
func attribute(_ e: AXUIElement, _ name: String) -> CFTypeRef? {
    var v: CFTypeRef?
    return AXUIElementCopyAttributeValue(e, name as CFString, &v) == .success ? v : nil
}
if args.first == "--windows" {
    let wanted = args.firstIndex(of: "--press").map { args[$0 + 1] }
    var button: AXUIElement?
    var lines = 0
    func walk(_ e: AXUIElement, _ depth: Int) {
        if depth > 25 || lines > 120 { return }
        let role = attribute(e, kAXRoleAttribute) as? String ?? ""
        let words = [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute].compactMap { attribute(e, $0) as? String }.filter { !$0.isEmpty }.joined(separator: " / ")
        if !words.isEmpty && ["AXButton", "AXStaticText", "AXWindow", "AXSheet"].contains(role) {
            print("    \(role): \(words.prefix(160))"); lines += 1
            if role == "AXButton", let w = wanted, words.split(separator: "/").contains(where: { $0.trimmingCharacters(in: .whitespaces) == w }) { button = e }
        }
        for c in attribute(e, kAXChildrenAttribute) as? [AXUIElement] ?? [] { walk(c, depth + 1) }
    }
    for a in NSWorkspace.shared.runningApplications {
        let e = AXUIElementCreateApplication(a.processIdentifier)
        AXUIElementSetMessagingTimeout(e, 2)
        guard let windows = attribute(e, kAXWindowsAttribute) as? [AXUIElement], !windows.isEmpty, a.bundleIdentifier != "com.apple.finder" else { continue }
        print("  WINDOWS of \(a.bundleIdentifier ?? a.localizedName ?? "?")"); lines = 0
        windows.forEach { walk($0, 0) }
    }
    if let w = wanted {
        if let b = button { print("  PRESSED \(w): \(AXUIElementPerformAction(b, kAXPressAction as CFString).rawValue)"); pause(3) } else { print("  no button \(w)") }
    }
    exit(0)
}
if args.first == "--password-mode" {
    print("  password mode: \(EnableSecureEventInput()) on \(IsSecureEventInputEnabled())"); fflush(stdout)
    pause(Double(args[1]) ?? 30); exit(0)
}
if args.first == "--enable" {
    for s in sources(kTISPropertyInputSourceID, args[1]).prefix(1) { print("  asked macOS: \(TISEnableInputSource(s))") }
    exit(0)
}
func middle(_ e: AXUIElement) -> CGPoint? {
    guard let p = attribute(e, kAXPositionAttribute), let z = attribute(e, kAXSizeAttribute) else { return nil }
    var point = CGPoint.zero, size = CGSize.zero
    AXValueGetValue(p as! AXValue, .cgPoint, &point); AXValueGetValue(z as! AXValue, .cgSize, &size)
    return size.width > 0 ? CGPoint(x: point.x + size.width / 2, y: point.y + size.height / 2) : nil
}
func click(_ p: CGPoint) {
    for t in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
        CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap); pause(0.15)
    }
}
func menuItems(_ e: AXUIElement, _ depth: Int = 0) -> [AXUIElement] {
    if depth > 6 { return [] }
    if attribute(e, kAXRoleAttribute) as? String == kAXMenuItemRole as String { return [e] }
    return (attribute(e, kAXChildrenAttribute) as? [AXUIElement] ?? []).flatMap { menuItems($0, depth + 1) }
}
func title(_ e: AXUIElement) -> String { return attribute(e, kAXTitleAttribute) as? String ?? "" }
if args.first == "--picked" {
    let wanted = Int(args[1]) ?? 0
    for _ in 0..<20 where window().role != "AXTextArea" { pause(1) }
    app("com.apple.TextEdit")?.activate(options: [.activateAllWindows]); pause(1)
    let before = current()
    var menu: AXUIElement?
    for a in NSWorkspace.shared.runningApplications {
        let e = AXUIElementCreateApplication(a.processIdentifier)
        AXUIElementSetMessagingTimeout(e, 2)
        guard let bar = attribute(e, "AXExtrasMenuBar") else { continue }
        for item in attribute(bar as! AXUIElement, kAXChildrenAttribute) as? [AXUIElement] ?? [] {
            let name = [kAXTitleAttribute, kAXDescriptionAttribute, kAXIdentifierAttribute].compactMap { attribute(item, $0) as? String }.joined(separator: "/")
            if a.bundleIdentifier == "com.apple.TextInputMenuAgent" || name.lowercased().contains("textinput") { menu = item }
            else if CommandLine.arguments.contains("--show") { print("  menu bar: \(a.bundleIdentifier ?? "?") \(name)") }
        }
    }
    guard let m = menu, let p = middle(m) else { print("  RESULT keyboard menu not found"); exit(1) }
    click(p); pause(1)
    let items = menuItems(m)
    print("  keyboard menu: " + items.map { "\(title($0))\(attribute($0, kAXEnabledAttribute) as? Bool == false ? " (grey)" : "")" }.filter { !$0.isEmpty }.joined(separator: ", "))
    let picture = Process(); picture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture"); picture.arguments = ["-x", "/tmp/menu.png"]
    try? picture.run(); picture.waitUntilExit()
    let ours = items.filter { title($0) == "Rohingya Phonetic" }
    guard ours.count > wanted, let q = middle(ours[wanted]) else { press(53); print("  RESULT entry \(wanted) not in the menu"); exit(1) }
    click(q); pause(0.5)
    print("  before \(before)  picked \(current())  password mode \(IsSecureEventInputEnabled())  front \(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "-")")
    var steps: [String] = []
    for c in args.dropFirst(2).compactMap({ CGKeyCode($0) }) { press(c); pause(0.4); steps.append(codePoints(window().text)) }
    print("  after each key: \(steps.joined(separator: " | "))")
    print("  RESULT \(steps.last ?? "-")"); exit(0)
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

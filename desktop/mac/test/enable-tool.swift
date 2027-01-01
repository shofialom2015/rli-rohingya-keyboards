// Registers an input method bundle with macOS, switches its input sources on (the input method first, then its
// modes) and prints what macOS answers. Usage: enable-tool <path to .app> <bundle id> [look]
import Carbon
import Foundation

func text(_ s: TISInputSource, _ key: CFString) -> String {
    guard let p = TISGetInputSourceProperty(s, key) else { return "" }
    return Unmanaged<CFString>.fromOpaque(p).takeUnretainedValue() as String
}
func flag(_ s: TISInputSource, _ key: CFString) -> Bool {
    guard let p = TISGetInputSourceProperty(s, key) else { return false }
    return CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(p).takeUnretainedValue())
}
let path = CommandLine.arguments[1], bundle = CommandLine.arguments[2]
let look = CommandLine.arguments.count > 3
if !look { print("register: \(TISRegisterInputSource(URL(fileURLWithPath: path) as CFURL))") }
let filter = [kTISPropertyBundleID as String: bundle] as CFDictionary
let list = (TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource]) ?? []
print("sources: \(list.count)")
let ordered = list.sorted { text($0, kTISPropertyInputSourceID).count < text($1, kTISPropertyInputSourceID).count }
for s in ordered {
    let id = text(s, kTISPropertyInputSourceID)
    var line = "\(id) | \(text(s, kTISPropertyLocalizedName)) | type \(text(s, kTISPropertyInputSourceType))"
    line += " | can be switched on \(flag(s, kTISPropertyInputSourceIsEnableCapable)) | can be chosen \(flag(s, kTISPropertyInputSourceIsSelectCapable))"
    line += " | on \(flag(s, kTISPropertyInputSourceIsEnabled))"
    if !look && flag(s, kTISPropertyInputSourceIsEnableCapable) { line += " | switch on: \(TISEnableInputSource(s))" }
    print(line)
}

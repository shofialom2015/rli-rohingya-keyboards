// Prints the input sources of this keyboard as macOS lists them: id, name shown, switched on or not.
// Usage: swift list-sources.swift
import Carbon

func text(_ source: TISInputSource, _ key: CFString) -> String {
    guard let p = TISGetInputSourceProperty(source, key) else { return "" }
    return Unmanaged<CFString>.fromOpaque(p).takeUnretainedValue() as String
}
func flag(_ source: TISInputSource, _ key: CFString) -> Bool {
    guard let p = TISGetInputSourceProperty(source, key) else { return false }
    return CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(p).takeUnretainedValue())
}
let all = (TISCreateInputSourceList(nil, true).takeRetainedValue() as NSArray) as! [TISInputSource]
var found = 0
for s in all {
    let id = text(s, kTISPropertyInputSourceID)
    if id.lowercased().contains("rohingya") {
        found += 1
        print("\(id) | \(text(s, kTISPropertyLocalizedName)) | on: \(flag(s, kTISPropertyInputSourceIsEnabled))")
    }
}
print("sources found: \(found)")

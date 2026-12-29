// macOS check of the plain layout bundle: registers "Rohingya Phonetic Keyboard.bundle", asks macOS for its
// compiled key table and types every key (UCKeyTranslate). Compares with expect.json (from layoutD.json).
// Usage: swift keylayout-test.swift <bundle path> <expect.json>      Exit code 0 = PASS.
import Carbon
import Foundation

let args = CommandLine.arguments
let bundle = URL(fileURLWithPath: args[1])
let expect = try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: args[2]))) as! [[Any]]
let st = TISRegisterInputSource(bundle as CFURL)
print("register:", st)
// Find the layout by its bundle id (macOS makes the source id "<bundle id>.keylayout.<name>"), or by its name.
let bundleID = Bundle(url: bundle)?.bundleIdentifier ?? "org.rohingyalanguageinstitute.keyboardlayout.rli-rohingya-phonetic"
func prop(_ s: TISInputSource, _ k: CFString) -> String? {
    guard let p = TISGetInputSourceProperty(s, k) else { return nil }
    return Unmanaged<CFString>.fromOpaque(p).takeUnretainedValue() as String
}
var src: TISInputSource? = nil
for _ in 0..<20 {
    let all = TISCreateInputSourceList(nil, true)?.takeRetainedValue() as? [TISInputSource] ?? []
    src = all.first { s in
        let sid = prop(s, kTISPropertyInputSourceID) ?? ""
        return (sid.hasPrefix(bundleID) || prop(s, kTISPropertyLocalizedName) == "Rohingya Phonetic Keyboard")
            && TISGetInputSourceProperty(s, kTISPropertyUnicodeKeyLayoutData) != nil
    }
    if src != nil { print("found:", prop(src!, kTISPropertyInputSourceID) ?? "?"); break }
    Thread.sleep(forTimeInterval: 0.5)
}
guard let s = src, let raw = TISGetInputSourceProperty(s, kTISPropertyUnicodeKeyLayoutData) else {
    print("MAC KEYLAYOUT TEST: FAIL (macOS did not load the layout)"); exit(1)
}
let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
var fails = 0
data.withUnsafeBytes { (p: UnsafeRawBufferPointer) in
    let layout = p.bindMemory(to: UCKeyboardLayout.self).baseAddress!
    for e in expect {
        // e = [[code, mods], [code, mods], ...] typed in order (Sakin state carried), then the expected text
        let keys = e[0] as! [[Int]], want = e[1] as! String
        var dead: UInt32 = 0; var got = ""
        for k in keys {
            var len = 0; var chars = [UniChar](repeating: 0, count: 8)
            UCKeyTranslate(layout, UInt16(k[0]), UInt16(kUCKeyActionDown), (UInt32(k[1]) >> 8) & 0xFF, UInt32(LMGetKbdType()),
                           0, &dead, 8, &len, &chars)
            got += String(utf16CodeUnits: chars, count: len)
        }
        if got != want { fails += 1; print("FAIL keys \(keys): got \(got.unicodeScalars.map { String($0.value, radix: 16) }) want \(want.unicodeScalars.map { String($0.value, radix: 16) })") }
    }
}
print("checked \(expect.count) key sequences, \(fails) failed")
print("MAC KEYLAYOUT TEST: \(fails == 0 ? "PASS" : "FAIL")")
exit(fails == 0 ? 0 : 1)

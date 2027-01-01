// Switches the plain layout on one call at a time and says after each call whether System Settings is running.
//   swift enable-steps.swift "/Library/Keyboard Layouts/Rohingya Phonetic Keyboard.bundle" <bundle id>
import Carbon
import Foundation

func settingsRunning() -> Bool {
    let check = Process()
    check.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
    check.arguments = ["-x", "System Settings"]
    check.standardOutput = FileHandle.nullDevice
    try? check.run()
    check.waitUntilExit()
    return check.terminationStatus == 0
}

func report(_ step: String) {
    Thread.sleep(forTimeInterval: 4)
    print("\(step): System Settings running = \(settingsRunning())")
}

let path = CommandLine.arguments[1]
let bundle = CommandLine.arguments[2]
report("start")
let registered = TISRegisterInputSource(URL(fileURLWithPath: path) as CFURL)
report("after register (\(registered))")
let filter = [kTISPropertyBundleID as String: bundle] as CFDictionary
let list = (TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource]) ?? []
report("after listing (\(list.count) found)")
func isOn(_ source: TISInputSource) -> Bool {
    guard let value = TISGetInputSourceProperty(source, kTISPropertyInputSourceIsEnabled) else { return false }
    return CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(value).takeUnretainedValue())
}
print("on before: \(list.map(isOn))")
for source in list {
    let result = TISEnableInputSource(source)
    report("after enable (\(result)), on now: \(list.map(isOn))")
    if isOn(source) { break }
}

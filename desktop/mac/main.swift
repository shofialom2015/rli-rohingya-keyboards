// Rohingya Phonetic Keyboard for Mac (InputMethodKit).
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
import Cocoa
import InputMethodKit
import Carbon

/// Run once by the installer for the person signed in ("--enable"): registers the keyboard with macOS and turns it
/// on, so it is in the input menu (top right) straight after installing, with nothing to set up.
/// macOS asks nothing for this: it is the same as adding it in System Settings > Keyboard > Text Input.
if CommandLine.arguments.contains("--enable") {
    let url = Bundle.main.bundleURL as CFURL
    _ = TISRegisterInputSource(url)
    let filter = [kTISPropertyBundleID as String: Bundle.main.bundleIdentifier ?? ""] as CFDictionary
    var enabled = 0
    for _ in 0..<20 {   // macOS can take a moment to list a newly registered input method
        if let list = TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource] {
            for src in list {
                guard let cap = TISGetInputSourceProperty(src, kTISPropertyInputSourceIsEnableCapable) else { continue }
                if CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(cap).takeUnretainedValue()),
                   TISEnableInputSource(src) == noErr { enabled += 1 }
            }
        }
        if enabled > 0 { break }
        Thread.sleep(forTimeInterval: 0.5)
    }
    exit(enabled > 0 ? 0 : 1)
}

let connectionName = Bundle.main.infoDictionary?["InputMethodConnectionName"] as? String ?? "RohingyaKeyboardRLI_Connection"
let server = IMKServer(name: connectionName, bundleIdentifier: Bundle.main.bundleIdentifier)
_ = server
/// Word suggestions (same list and rules as the phone keyboard) in Apple's own one-row candidate window.
let candidatesWindow = IMKCandidates(server: server, panelType: kIMKSingleRowSteppingCandidatePanel)
if let f = NSFont(name: "RLISans-Regular", size: 18) {
    candidatesWindow?.setAttributes([NSAttributedString.Key.font: f])
}
NSApplication.shared.run()

// Rohingya Phonetic Keyboard for Mac (InputMethodKit).
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
import Cocoa
import InputMethodKit
import Carbon

/// Turning the keyboard on for the person signed in, so it is in the input menu and in System Settings > Keyboard >
/// Text Input straight after installing, with nothing to set up.
///
/// What macOS allows (measured 1 Jan 2027 on macOS 15.8 and 26.5 to 26.7): a program may switch on a keyboard
/// LAYOUT, and macOS saves it in the person's list at once. A keyboard PROGRAM (this input method) it does not
/// switch on: the request is passed to Keyboard settings, which does not know an input method installed during
/// the running session, and the call still answers "no error". So the installer's package carries the plain layout
/// "Rohingya Phonetic Keyboard" as well, and that is what is switched on here. The input method is not asked for
/// here, because every such request opens System Settings.
///   --enable       registers the layout with macOS and turns it on; tries for about a minute.
///   --enable-once  the same, but only once for each installed copy and each person: started by the installer and at
///                  sign-in (see installer/com.shofialom.RLIRohingyaPhonetic.enable.plist), so a keyboard the person
///                  took out of the list later stays out until the next install.
///   --enable-try   one attempt. Every attempt is a program run of its own, because a running program keeps the
///                  list of input sources it read first and does not see a keyboard that macOS listed afterwards.
enum TurnOn {
    static let stampKey = "TurnedOnForCopy"
    static let layoutPath = "/Library/Keyboard Layouts/Rohingya Phonetic Keyboard.bundle"
    static let layoutBundle = "org.rohingyalanguageinstitute.keyboardlayout.rli-rohingya-phonetic"

    /// One attempt: true when the layout is switched on afterwards.
    static func attempt() -> Bool {
        _ = TISRegisterInputSource(URL(fileURLWithPath: layoutPath) as CFURL)
        let filter = [kTISPropertyBundleID as String: layoutBundle] as CFDictionary
        guard let list = TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource] else { return false }
        // macOS can list the layout twice. One request is enough, and a second one for a layout that is already
        // on opens System Settings, so this stops at the first copy that is on.
        if list.contains(where: { flag($0, kTISPropertyInputSourceIsEnabled) }) { return true }
        for source in list where flag(source, kTISPropertyInputSourceIsEnableCapable) {
            _ = TISEnableInputSource(source)
            if flag(source, kTISPropertyInputSourceIsEnabled) { return true }
        }
        return false
    }

    /// Attempts in fresh program runs, two seconds apart, for about a minute.
    static func run() -> Bool {
        guard let program = Bundle.main.executableURL else { return false }
        for round in 0..<30 {
            if round > 0 { Thread.sleep(forTimeInterval: 2) }
            let child = Process()
            child.executableURL = program
            child.arguments = ["--enable-try"]
            guard (try? child.run()) != nil else { continue }
            child.waitUntilExit()
            if child.terminationStatus == 0 { return true }
        }
        return false
    }

    /// Names the installed copy: the time its program file was written.
    static func stamp() -> String {
        let path = Bundle.main.executablePath ?? ""
        let written = (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date
        return String(Int(written?.timeIntervalSince1970 ?? 0))
    }

    private static func flag(_ source: TISInputSource, _ key: CFString) -> Bool {
        guard let value = TISGetInputSourceProperty(source, key) else { return false }
        return CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(value).takeUnretainedValue())
    }
}

if CommandLine.arguments.contains("--enable-try") {
    exit(TurnOn.attempt() ? 0 : 1)
}
if CommandLine.arguments.contains("--enable-once") {
    let copy = TurnOn.stamp()
    if UserDefaults.standard.string(forKey: TurnOn.stampKey) == copy { exit(0) }
    let done = TurnOn.run()
    if done { UserDefaults.standard.set(copy, forKey: TurnOn.stampKey); UserDefaults.standard.synchronize() }
    exit(done ? 0 : 1)
}
if CommandLine.arguments.contains("--enable") {
    exit(TurnOn.run() ? 0 : 1)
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

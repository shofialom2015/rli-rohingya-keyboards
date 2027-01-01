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
///   --enable-look  looks whether the layout is on; asks macOS for nothing.
///   --enable-try   one attempt. Every attempt is a program run of its own, because a running program keeps the
///                  list of input sources it read first and does not see a keyboard that macOS listed afterwards.
enum TurnOn {
    static let stampKey = "TurnedOnForCopy"
    static let layoutPath = "/Library/Keyboard Layouts/Rohingya Phonetic Keyboard.bundle"
    static let layoutBundle = "org.rohingyalanguageinstitute.keyboardlayout.rli-rohingya-phonetic"

    /// What one program run found.
    enum Result: Int32 { case on = 0, notListed = 1, asked = 2 }

    private static func copies() -> [TISInputSource] {
        let filter = [kTISPropertyBundleID as String: layoutBundle] as CFDictionary
        return (TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource]) ?? []
    }

    /// Looks only: is the layout on?
    static func check() -> Result {
        let list = copies()
        if list.isEmpty { return .notListed }
        return list.contains(where: { flag($0, kTISPropertyInputSourceIsEnabled) }) ? .on : .asked
    }

    /// One attempt. macOS is asked at most once, and for one copy only: it can list the layout twice, and a second
    /// request opens System Settings.
    static func attempt() -> Result {
        _ = TISRegisterInputSource(URL(fileURLWithPath: layoutPath) as CFURL)
        let list = copies()
        if list.contains(where: { flag($0, kTISPropertyInputSourceIsEnabled) }) { return .on }
        guard let source = list.first(where: { flag($0, kTISPropertyInputSourceIsEnableCapable) }) else { return .notListed }
        _ = TISEnableInputSource(source)
        return flag(source, kTISPropertyInputSourceIsEnabled) ? .on : .asked
    }

    /// The person already uses the keyboard program itself: the layout would be a second entry of the same name.
    static func programIsOn() -> Bool {
        guard let id = Bundle.main.bundleIdentifier else { return false }
        let filter = [kTISPropertyInputSourceID as String: id] as CFDictionary
        let list = (TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource]) ?? []
        return list.contains(where: { flag($0, kTISPropertyInputSourceIsEnabled) })
    }

    /// Program runs of their own, two seconds apart: attempts until macOS lists the layout (about a minute at
    /// most) and has been asked once, then looks only (ten times). `asked` says that the one request was made.
    static func run() -> (on: Bool, asked: Bool) {
        guard let program = Bundle.main.executableURL else { return (false, false) }
        var asked = false, looks = 0
        for round in 0..<30 {
            if round > 0 { Thread.sleep(forTimeInterval: 2) }
            let child = Process()
            child.executableURL = program
            child.arguments = [asked ? "--enable-look" : "--enable-try"]
            guard (try? child.run()) != nil else { continue }
            child.waitUntilExit()
            switch Result(rawValue: child.terminationStatus) {
            case .on?: return (true, true)
            case .asked?: asked = true
            default: break
            }
            if asked { looks += 1; if looks > 10 { break } }
        }
        return (false, asked)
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
    exit(TurnOn.attempt().rawValue)
}
if CommandLine.arguments.contains("--enable-look") {
    exit(TurnOn.check().rawValue)
}
if CommandLine.arguments.contains("--enable-once") {
    let copy = TurnOn.stamp()
    if UserDefaults.standard.string(forKey: TurnOn.stampKey) == copy { exit(0) }
    let result = TurnOn.programIsOn() ? (on: true, asked: true) : TurnOn.run()
    // Once macOS has been asked, this copy does not ask again at later sign-ins, whatever the answer was.
    if result.asked { UserDefaults.standard.set(copy, forKey: TurnOn.stampKey); UserDefaults.standard.synchronize() }
    exit(result.on ? 0 : 1)
}
if CommandLine.arguments.contains("--enable") {
    exit(TurnOn.run().on ? 0 : 1)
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

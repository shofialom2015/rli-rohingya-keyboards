// Rohingya Phonetic Keyboard for Mac (InputMethodKit).
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
import Cocoa
import InputMethodKit
import Carbon

/// Asking macOS to switch the keyboard on for the person signed in, straight after installing.
///
/// What macOS allows (measured 1 Jan 2027 on macOS 26.5 with its system protection on): a request to switch a
/// keyboard on is passed to Keyboard settings, which puts Apple's own question to the person ("Allow ... to enable
/// ...?"). Nothing answers that question for them. So the keyboard is asked for once, for each installed copy
/// and each person, and never again. Keyboard settings must know the keyboard for the request to be taken.
///   --enable       makes the keyboard known to macOS and asks for it to be switched on; waits about a minute.
///   --enable-once  the same, but only once for each installed copy and each person: started by the installer and at
///                  sign-in (see installer/com.shofialom.RLIRohingyaPhonetic.enable.plist), so a keyboard the person
///                  took out of the list later stays out until the next install.
///   --enable-look  looks whether the keyboard is on; asks macOS for nothing.
///   --enable-try   one attempt. Every attempt is a program run of its own, because a running program keeps the
///                  list of input sources it read first and does not see a keyboard that macOS listed afterwards.
enum TurnOn {
    static let stampKey = "TurnedOnForCopy"
    static let layoutPath = NSHomeDirectory() + "/Library/Keyboard Layouts/Rohingya Phonetic Keyboard.bundle"
    static let layoutBundle = "org.rohingyalanguageinstitute.keyboardlayout.rli-rohingya-phonetic"

    /// What one program run found.
    enum Result: Int32 { case on = 0, notListed = 1, asked = 2 }

    /// The keyboard program itself, as macOS lists it (not its typing mode, which always reads as on).
    private static func program() -> TISInputSource? {
        guard let id = Bundle.main.bundleIdentifier else { return nil }
        let filter = [kTISPropertyInputSourceID as String: id] as CFDictionary
        return (TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource])?.first
    }

    /// Looks only: is the keyboard on?
    static func check() -> Result {
        guard let source = program() else { return .notListed }
        return flag(source, kTISPropertyInputSourceIsEnabled) ? .on : .asked
    }

    /// One attempt. macOS is asked at most once: it answers with its own question to the person ("Allow ...?"),
    /// and a second request would only open System Settings again. The plain layout is made known as well,
    /// because the Keyboard Viewer draws its keys; it is not switched on.
    static func attempt() -> Result {
        _ = TISRegisterInputSource(URL(fileURLWithPath: layoutPath) as CFURL)
        _ = TISRegisterInputSource(Bundle.main.bundleURL as CFURL)
        guard let source = program() else { return .notListed }
        if flag(source, kTISPropertyInputSourceIsEnabled) { return .on }
        _ = TISEnableInputSource(source)
        return flag(source, kTISPropertyInputSourceIsEnabled) ? .on : .asked
    }

    /// Program runs of their own, two seconds apart: attempts until macOS lists the keyboard (about a minute at
    /// most) and has been asked once, then looks only (ten times). `asked` says that the one request was made.
    static func run(onAsked: () -> Void = {}) -> (on: Bool, asked: Bool) {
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
            case .on?: if !asked { onAsked() }; return (true, true)
            case .asked?: if !asked { onAsked() }; asked = true
            default: break
            }
            if asked { looks += 1; if looks > 10 { break } }
        }
        return (false, asked)
    }

    /// Names the installed copy: its version and the size of its program file.
    static func stamp() -> String {
        let path = Bundle.main.executablePath ?? ""
        let size = ((try? FileManager.default.attributesOfItem(atPath: path))?[.size] as? NSNumber)?.intValue ?? 0
        let version = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
        return "\(version)-\(size)"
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
    // Once macOS has been asked, this copy does not ask again at later sign-ins, whatever the answer was.
    let result = TurnOn.run(onAsked: { UserDefaults.standard.set(copy, forKey: TurnOn.stampKey); UserDefaults.standard.synchronize() })
    exit(result.on ? 0 : 1)
}
if CommandLine.arguments.contains("--enable") {
    exit(TurnOn.run().on ? 0 : 1)
}

// macOS 26 accepts one connection name only: the bundle identifier followed by "_Connection". Under any other
// name it refuses the keyboard ("unrecognized 'InputMethodConnectionName' value") and no app can reach it.
let bundleID = Bundle.main.bundleIdentifier ?? "com.shofialom.inputmethod.RLIRohingyaPhonetic"
let connectionName = Bundle.main.infoDictionary?["InputMethodConnectionName"] as? String ?? bundleID + "_Connection"
let server = IMKServer(name: connectionName, bundleIdentifier: bundleID)
_ = server
/// Word suggestions (same list and rules as the phone keyboard) in Apple's own one-row candidate window.
let candidatesWindow = IMKCandidates(server: server, panelType: kIMKSingleRowSteppingCandidatePanel)
if let f = NSFont(name: "RLISans-Regular", size: 18) {
    candidatesWindow?.setAttributes([NSAttributedString.Key.font: f])
}
NSApplication.shared.run()

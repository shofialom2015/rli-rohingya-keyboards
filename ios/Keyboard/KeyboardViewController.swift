// Rohingya Phonetic Keyboard: keyboard extension.
// Full Access is not requested. The extension has no network access and stores nothing that is typed.
import UIKit

final class KeyboardViewController: UIInputViewController, TextHost {
    private var kv: KeyboardView!
    private var heightC: NSLayoutConstraint?

    override func viewDidLoad() {
        super.viewDidLoad()
        kv = KeyboardView(host: self)
        kv.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(kv)
        NSLayoutConstraint.activate([
            kv.leadingAnchor.constraint(equalTo: view.leadingAnchor), kv.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            kv.topAnchor.constraint(equalTo: view.topAnchor), kv.bottomAnchor.constraint(equalTo: view.bottomAnchor)])
    }
    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        let h = kv.preferredHeight
        if heightC == nil {
            heightC = view.heightAnchor.constraint(equalToConstant: h); heightC?.priority = UILayoutPriority(999); heightC?.isActive = true
        } else if heightC?.constant != h { heightC?.constant = h }
    }
    // Touch state is reset whenever the keyboard is shown or hidden, so no key or slide can be left half pressed.
    override func viewWillAppear(_ animated: Bool) { super.viewWillAppear(animated); kv?.resetTouch(); kv?.startInput() }
    override func viewWillDisappear(_ animated: Bool) { kv?.resetTouch(); super.viewWillDisappear(animated) }
    override func textDidChange(_ textInput: UITextInput?) { kv?.textDidChange() }
    override func selectionDidChange(_ textInput: UITextInput?) { kv?.textDidChange() }

    // TextHost
    var textBefore: String? { textDocumentProxy.documentContextBeforeInput }
    var textAfter: String? { textDocumentProxy.documentContextAfterInput }
    var isSecureField: Bool { textDocumentProxy.isSecureTextEntry == true }
    var isPlainField: Bool {
        let p = textDocumentProxy
        if p.isSecureTextEntry == true { return true }
        switch p.keyboardType ?? .default {
        case .URL, .emailAddress, .numberPad, .phonePad, .decimalPad, .numbersAndPunctuation, .asciiCapableNumberPad, .webSearch: return true
        default: return p.textContentType == .URL || p.textContentType == .emailAddress || p.textContentType == .password
        }
    }
    var returnLabel: String? {
        switch textDocumentProxy.returnKeyType ?? .default {
        case .go, .route, .join: return "go"
        case .search, .google, .yahoo: return "search"
        case .send: return "send"
        case .done: return "done"
        case .next: return "next"
        case .continue: return "continue"
        default: return nil
        }
    }
    /// Boxes that take English keys only: passwords.
    var keyboardKind: String {
        let p = textDocumentProxy
        if p.isSecureTextEntry == true || p.textContentType == .password || p.textContentType == .newPassword { return "pass" }
        // Every other box, email, address, search and web-address boxes included, keeps the Rohingya keys
        // (people search in Rohingya from Chrome's and Safari's address bars). English only when the user
        // switches keyboards with the globe key.
        return ""
    }
    var needsGlobeKey: Bool { needsInputModeSwitchKey }
    func insert(_ s: String) { textDocumentProxy.insertText(s) }
    func deleteBackward() { textDocumentProxy.deleteBackward() }
    func moveCursor(utf16 offset: Int) { textDocumentProxy.adjustTextPosition(byCharacterOffset: offset) }
    func attachGlobe(_ b: UIButton) {
        b.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
    }

}

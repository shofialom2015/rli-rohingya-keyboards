// Rohingya Phonetic Keyboard: container application.
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
import UIKit
import WebKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let w = UIWindow(frame: UIScreen.main.bounds)
        let args = ProcessInfo.processInfo.arguments
        w.rootViewController = args.contains("-kbtest") || args.contains("-selftest") ? KeyboardTestViewController() : MainViewController()
        w.makeKeyAndVisible()
        window = w
        return true
    }
    func applicationDidBecomeActive(_ application: UIApplication) {
        if !ProcessInfo.processInfo.arguments.contains("-nostats") { Stats.touch() }
    }
}

/// The three setup screens and the documents (Manual, Privacy Policy, Terms of Use, About) are one local page.
/// Nothing is loaded from the internet.
final class MainViewController: UIViewController, WKScriptMessageHandler, WKNavigationDelegate {
    private var web: WKWebView!
    static let extensionID = "com.shofialom.rohingyakeyboard.keyboard"
    static var version: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        return b.isEmpty ? v : "\(v) (build \(b))"   // About shows the build number, like Android
    }

    /// True when the person has switched on the keyboard in Settings.
    static var keyboardEnabled: Bool {
        if ProcessInfo.processInfo.arguments.contains("-enabled") { return true }
        let list = UserDefaults.standard.object(forKey: "AppleKeyboards") as? [String] ?? []
        return list.contains(extensionID)
    }
    private func stateScript() -> String { "window.__enabled=\(MainViewController.keyboardEnabled ? 1 : 0);window.__version='\(MainViewController.version)';" }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.043, green: 0.4, blue: 0.137, alpha: 1)
        let c = WKWebViewConfiguration()
        c.userContentController.add(self, name: "app")
        c.userContentController.addUserScript(WKUserScript(source: stateScript(), injectionTime: .atDocumentStart, forMainFrameOnly: true))
        c.websiteDataStore = .nonPersistent()
        if UIDevice.current.userInterfaceIdiom == .pad {
            // iPad: the phone layout is drawn at a fixed width and scaled to fill the screen.
            c.userContentController.addUserScript(WKUserScript(source: "var m=document.querySelector('meta[name=viewport]');if(m)m.setAttribute('content','width=520,user-scalable=no');",
                                                               injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }
        web = WKWebView(frame: .zero, configuration: c)
        web.navigationDelegate = self
        web.isOpaque = false
        web.backgroundColor = .white
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.scrollView.bounces = false
        web.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(web)
        NSLayoutConstraint.activate([
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor), web.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            web.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor), web.bottomAnchor.constraint(equalTo: view.bottomAnchor)])
        if let u = Bundle.main.url(forResource: "app", withExtension: "html") { web.loadFileURL(u, allowingReadAccessTo: u.deletingLastPathComponent()) }
        NotificationCenter.default.addObserver(self, selector: #selector(becameActive), name: UIApplication.didBecomeActiveNotification, object: nil)
    }
    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    @objc private func becameActive() { web.evaluateJavaScript(stateScript() + "window.refresh&&window.refresh();") }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // Screenshot hook for the cloud build: -js "<script>" runs once after loading.
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-js"), i + 1 < a.count { webView.evaluateJavaScript(a[i + 1]) }
    }
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        // Only the local page may load. External links open in Safari.
        if let u = action.request.url, u.isFileURL || u.scheme == "about" { decisionHandler(.allow); return }
        // Only links to the designer's website open, and only in Safari. Every other navigation is cancelled.
        if action.navigationType == .linkActivated, let u = action.request.url, u.scheme == "https",
           let h = u.host?.lowercased(), h == "www.shofialom.com" || h == "shofialom.com" { UIApplication.shared.open(u) }
        decisionHandler(.cancel)
    }
    func userContentController(_ uc: WKUserContentController, didReceive message: WKScriptMessage) {
        if (message.body as? String) == "enable", let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) }
    }
}

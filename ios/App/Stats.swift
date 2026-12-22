// Anonymous usage statistics, sent only by this application (never by the keyboard).
// Sends: application version, platform, iOS version, device model, language and region settings.
// Never sends: typed text, any identifier, any account. At most one "day" message per day of use and
// one "active" message per 15 minutes of use, over an encrypted connection (HTTPS).
import UIKit

enum Stats {
    private static let url = URL(string: "https://www.shofialom.com/wp-json/rli-kbd/v1/ping")!
    static func touch() {
        let d = UserDefaults.standard, now = Date()
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "UTC"); f.dateFormat = "yyyy-MM-dd"
        let day = f.string(from: now)
        let newDay = d.string(forKey: "statsDay") != day
        let active = now.timeIntervalSince1970 - d.double(forKey: "statsActive") >= 15 * 60
        if !newDay && !active { return }
        if newDay { d.set(day, forKey: "statsDay") }
        d.set(now.timeIntervalSince1970, forKey: "statsActive")
        if newDay { send("d") }
        send("a")
    }
    private static var model: String {
        var u = utsname(); uname(&u)
        let m = withUnsafeBytes(of: &u.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        return "Apple " + m
    }
    private static func send(_ kind: String) {
        let body: [String: String] = ["k": kind, "p": "ios", "v": Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
                                      "os": UIDevice.current.systemVersion, "m": model,
                                      "l": Locale.current.languageCode ?? "", "c": Locale.current.regionCode ?? ""]
        var r = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 5)
        r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.setValue("RohingyaKeyboard", forHTTPHeaderField: "User-Agent")
        r.httpBody = try? JSONSerialization.data(withJSONObject: body)
        let cfg = URLSessionConfiguration.ephemeral; cfg.httpCookieStorage = nil; cfg.urlCache = nil
        URLSession(configuration: cfg).dataTask(with: r).resume()
    }
}

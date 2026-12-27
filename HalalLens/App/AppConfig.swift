import Foundation

enum AppConfig {
    static let website = URL(string: "https://qaharpa.github.io/HalalHai/")!
    static let privacyPage = URL(string: "https://qaharpa.github.io/HalalHai/privacy.html")!
    static let supportPage = URL(string: "https://qaharpa.github.io/HalalHai/support.html")!
    static let productDatabase = URL(string: "https://world.openfoodfacts.org")!

    /// Open Food Facts asks every app to say what it is and how to reach its maker.
    static var userAgent: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        return "HalalHai/\(version) (\(supportPage.absoluteString))"
    }
}

import Foundation

enum AppConfig {
    static let website = URL(string: "https://qaharpa.github.io/HalalHai/")!
    static let privacyPage = URL(string: "https://qaharpa.github.io/HalalHai/privacy.html")!
    static let supportPage = URL(string: "https://qaharpa.github.io/HalalHai/support.html")!
    static let productDatabase = URL(string: "https://world.openfoodfacts.org")!
    static let beautyDatabase = URL(string: "https://world.openbeautyfacts.org")!
    /// Says which inbox feedback goes to. It is public on the website too, and can't be used to read anything.
    static let feedbackKey = "478cc7a5-622a-4d2f-8def-bfd053a2918d"

    /// Open Food Facts asks every app to say what it is and how to reach its maker.
    static var userAgent: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        return "HalalHai/\(version) (\(supportPage.absoluteString))"
    }
}

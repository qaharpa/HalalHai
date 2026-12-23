import Foundation

/// Change these before you release the app.
enum AppConfig {
    /// Open Food Facts asks every app to identify itself with a contact address.
    static let contactEmail = "your-email@example.com"
    static let productDatabase = URL(string: "https://world.openfoodfacts.org")!

    static var userAgent: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        return "HalalLens/\(version) (\(contactEmail))"
    }
}

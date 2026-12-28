import SwiftUI

/// The Apple Watch app. A watch has no camera for apps, so instead of scanning, the person says or types an ingredient.
/// It uses the same rules and texts as the iPhone and iPad app, and works without a connection.
@main
struct HalalWatchApp: App {
    @StateObject private var store = WatchStore()

    var body: some Scene {
        WindowGroup {
            AskView()
                .environmentObject(store)
                .environment(\.locale, Locale(identifier: store.language.rawValue))
        }
    }
}

@MainActor
final class WatchStore: ObservableObject {
    @Published var language: AppLanguage {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: "language") }
    }
    @Published private(set) var recent: [String] {
        didSet { UserDefaults.standard.set(recent, forKey: "recent") }
    }

    init() {
        let preferred = Locale.preferredLanguages.lazy.compactMap { AppLanguage(rawValue: String($0.prefix(2))) }.first
        language = UserDefaults.standard.string(forKey: "language").flatMap(AppLanguage.init(rawValue:)) ?? preferred ?? .en
        recent = UserDefaults.standard.stringArray(forKey: "recent") ?? []
    }

    /// For the content only. The clock and the back button keep the watch's own direction, so they never overlap.
    var direction: LayoutDirection { language.isRightToLeft ? .rightToLeft : .leftToRight }

    func remember(_ text: String) {
        recent = Array(([text] + recent.filter { $0.caseInsensitiveCompare(text) != .orderedSame }).prefix(8))
    }

    func t(_ key: String) -> String {
        let row = Self.table[key]
        return row?[language.rawValue] ?? row?["en"] ?? key
    }

    private static let table: [String: [String: String]] = {
        guard let url = Bundle.main.url(forResource: "Strings", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let table = try? JSONDecoder().decode([String: [String: String]].self, from: data) else {
            assertionFailure("Strings.json is missing or damaged")
            return [:]
        }
        return table
    }()
}

/// What the watch says about one ingredient.
struct WatchAnswer {
    var status: HalalStatus
    var titleKey: String
    var textKey: String?
    var findings: [Finding]

    init(_ text: String) {
        var input = CheckInput(source: .typed)
        input.ingredients = Self.additive(text)
        let verdict = input.verdict
        findings = verdict.findings
        switch verdict.status {
        case .haram: (status, titleKey, textKey) = (.haram, "status.haram", "watch.haram")
        case .doubtful: (status, titleKey, textKey) = (.doubtful, "status.doubtful", "watch.doubtful")
        // Something worth knowing, but neither haram nor doubtful, such as whey.
        case .halal where !verdict.findings.isEmpty: (status, titleKey, textKey) = (.unknown, "result.notes", nil)
        // One word can be misheard or misspelled, so not finding it never counts as halal here.
        case .halal, .unknown: (status, titleKey, textKey) = (.unknown, "watch.noList", "watch.unlisted")
        }
    }

    /// People often say only the number: "471" means E471.
    private static func additive(_ text: String) -> String {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.range(of: "^[0-9]{3,4}[a-i]?$", options: .regularExpression) == nil ? text : "E" + text
    }
}

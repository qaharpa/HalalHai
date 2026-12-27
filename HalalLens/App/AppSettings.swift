import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case en, ar, ur, fr
    var id: String { rawValue }
    var name: String {
        switch self {
        case .en: return "English"
        case .ar: return "العربية"
        case .ur: return "اردو"
        case .fr: return "Français"
        }
    }
    var isRightToLeft: Bool { self == .ar || self == .ur }
}

/// One member of the family and what they need to be warned about.
struct Profile: Codable, Identifiable, Equatable {
    var id = UUID()
    /// Empty for the phone's owner until they add a name.
    var name = ""
    var needs: Set<DietNeed> = []
}

/// The person's choices, plus the text lookup for the chosen language.
@MainActor
final class AppSettings: ObservableObject {
    @Published var language: AppLanguage {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: "language") }
    }
    /// There is always at least one profile.
    @Published var profiles: [Profile] {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(profiles), forKey: "profiles") }
    }

    @Published var theme: AppTheme {
        didSet { Theme.current = theme; UserDefaults.standard.set(theme.rawValue, forKey: "theme") }
    }
    @Published var mode: AppMode {
        didSet { UserDefaults.standard.set(mode.rawValue, forKey: "mode") }
    }

    init() {
        let chosen = UserDefaults.standard.string(forKey: "theme").flatMap(AppTheme.init(rawValue:)) ?? .blue
        theme = chosen
        Theme.current = chosen
        mode = UserDefaults.standard.string(forKey: "mode").flatMap(AppMode.init(rawValue:)) ?? .auto
        let saved = UserDefaults.standard.string(forKey: "language")
        let preferred = Locale.preferredLanguages.lazy.compactMap { AppLanguage(rawValue: String($0.prefix(2))) }.first
        language = saved.flatMap(AppLanguage.init(rawValue:)) ?? preferred ?? .en
        let stored = UserDefaults.standard.data(forKey: "profiles").flatMap { try? JSONDecoder().decode([Profile].self, from: $0) } ?? []
        profiles = stored.isEmpty ? [Profile()] : stored
    }

    /// The chosen language with the phone's own region, so distances and dates follow local habits.
    var locale: Locale {
        guard let region = Locale.current.region?.identifier else { return Locale(identifier: language.rawValue) }
        return Locale(identifier: language.rawValue + "_" + region)
    }

    func name(of profile: Profile) -> String {
        profile.name.isEmpty ? t("family.me") : profile.name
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

extension View {
    /// Applies the chosen language and reading direction. Sheets need this too.
    @MainActor
    func localized(_ settings: AppSettings) -> some View {
        environment(\.locale, settings.locale)
            .environment(\.layoutDirection, settings.language.isRightToLeft ? .rightToLeft : .leftToRight)
    }
}

import SwiftUI

@main
struct HalalLensApp: App {
    @StateObject private var settings = AppSettings()
    @StateObject private var history = HistoryStore()
    // Home comes first on screen. The others keep their old numbers.
    @State private var tab = 4

    var body: some Scene {
        WindowGroup {
            RootView(tab: $tab)
                .environmentObject(settings)
                .environmentObject(history)
                .modifier(ReadingDirection(settings: settings))
                .tint(Theme.brand)
                .preferredColorScheme(settings.mode.scheme)
        }
    }
}

struct ReadingDirection: ViewModifier {
    @ObservedObject var settings: AppSettings
    @State private var built = false

    private var kind: Int { UserDefaults.standard.integer(forKey: "demoFix") }
    private var rtl: Bool { settings.language.isRightToLeft }

    private func windows() {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows {
                window.traitOverrides.layoutDirection = rtl ? .rightToLeft : .leftToRight
                if kind == 4 { window.semanticContentAttribute = rtl ? .forceRightToLeft : .forceLeftToRight }
            }
            if kind == 5 { scene.traitOverrides.layoutDirection = rtl ? .rightToLeft : .leftToRight }
        }
    }

    func body(content: Content) -> some View {
        switch kind {
        case 1: content.localized(settings).id(rtl)
        case 2, 4, 5: content.id(built).localized(settings).onChange(of: rtl, initial: true) { windows(); built = rtl }
        case 3: content.id(built).environment(\.locale, settings.locale).onChange(of: rtl, initial: true) { windows(); built = rtl }
        case 6: content.localized(settings).onChange(of: rtl, initial: true) { windows() }
        default: content.localized(settings)
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var settings: AppSettings

    @EnvironmentObject private var history: HistoryStore
    @Binding var tab: Int
    #if DEBUG
    private static var demoStarted = false
    #endif

    var body: some View {
        TabView(selection: $tab) {
            HomeView { tab = 0 }
                .tabItem { Label(settings.t("tab.home"), systemImage: "house") }
                .tag(4)
            ScanView()
                .tabItem { Label(settings.t("tab.scan"), systemImage: "barcode.viewfinder") }
                .tag(0)
            NearbyView()
                .tabItem { Label(settings.t("tab.nearby"), systemImage: "mappin.and.ellipse") }
                .tag(1)
            HistoryView()
                .tabItem { Label(settings.t("tab.history"), systemImage: "clock") }
                .tag(2)
            SettingsView()
                .tabItem { Label(settings.t("tab.settings"), systemImage: "gearshape") }
                .tag(3)
        }
        #if DEBUG
        // Used by the cloud build to take screenshots. Not included in App Store builds.
        .onAppear {
            if UserDefaults.standard.object(forKey: "startTab") != nil { tab = UserDefaults.standard.integer(forKey: "startTab") }
            if UserDefaults.standard.bool(forKey: "demo"), history.records.isEmpty { history.addSamples() }
            guard !Self.demoStarted else { return }
            Self.demoStarted = true
            // Changes the language while the app is open, as a person does in Settings: "ur,en".
            for (step, code) in (UserDefaults.standard.string(forKey: "demoSwitch") ?? "").split(separator: ",").enumerated() {
                guard let next = AppLanguage(rawValue: String(code)) else { continue }
                DispatchQueue.main.asyncAfter(deadline: .now() + 3 * Double(step + 1)) { settings.language = next }
            }
        }
        #endif
    }
}

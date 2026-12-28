import SwiftUI

@main
struct HalalLensApp: App {
    @StateObject private var settings = AppSettings()
    @StateObject private var history = HistoryStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(settings)
                .environmentObject(history)
                .localized(settings)
                .tint(Theme.brand)
                .preferredColorScheme(settings.mode.scheme)
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var settings: AppSettings

    @EnvironmentObject private var history: HistoryStore
    // Home comes first on screen. The others keep their old numbers.
    @State private var tab = 4

    private var rebuild: Bool {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "demoOldSwitch") { return false }
        #endif
        return settings.language.isRightToLeft
    }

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
        // Changing between left-to-right and right-to-left while the app is open can leave its lists in mirror writing,
        // so the screens are built again. The chosen tab is kept, because it is stored outside them.
        .id(rebuild)
        #if DEBUG
        // Used by the cloud build to take screenshots. Not included in App Store builds.
        .onAppear {
            if UserDefaults.standard.object(forKey: "startTab") != nil { tab = UserDefaults.standard.integer(forKey: "startTab") }
            if UserDefaults.standard.bool(forKey: "demo"), history.records.isEmpty { history.addSamples() }
            // Changes the language while the app is open, as a person does in Settings: "ur,en".
            for (step, code) in (UserDefaults.standard.string(forKey: "demoSwitch") ?? "").split(separator: ",").enumerated() {
                guard let next = AppLanguage(rawValue: String(code)) else { continue }
                DispatchQueue.main.asyncAfter(deadline: .now() + 3 * Double(step + 1)) { settings.language = next }
            }
        }
        #endif
    }
}

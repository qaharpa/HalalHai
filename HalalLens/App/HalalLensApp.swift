import SwiftUI

@main
struct HalalLensApp: App {
    @StateObject private var settings = AppSettings()
    @StateObject private var history = HistoryStore()
    // Home comes first on screen. The others keep their old numbers. Kept here so that it survives a change of direction.
    @State private var tab = 4

    var body: some Scene {
        WindowGroup {
            RootView(tab: $tab)
                .environmentObject(settings)
                .environmentObject(history)
                .localized(settings)
                // Going back from right-to-left to left-to-right while the app is open left the lists in mirror writing.
                // Everything is built again when the direction changes. This must stay outside `localized`, or it does not help.
                .id(settings.language.isRightToLeft)
                .tint(Theme.brand)
                .preferredColorScheme(settings.mode.scheme)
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

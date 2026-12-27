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
        }
        #endif
    }
}

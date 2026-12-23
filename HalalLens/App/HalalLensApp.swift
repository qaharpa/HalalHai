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
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var settings: AppSettings

    @EnvironmentObject private var history: HistoryStore
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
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
            tab = UserDefaults.standard.integer(forKey: "startTab")
            if UserDefaults.standard.bool(forKey: "demo"), history.records.isEmpty { history.addSamples() }
        }
        #endif
    }
}

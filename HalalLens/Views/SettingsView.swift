import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var history: HistoryStore
    @State private var isConfirmingClear = false
    @State private var isAdding = false
    @State private var newName = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(settings.t("settings.language"), selection: $settings.language) {
                        ForEach(AppLanguage.allCases) { Text($0.name).tag($0) }
                    }
                }
                Section {
                    ForEach(settings.profiles) { profile in
                        NavigationLink {
                            ProfileEditor(profileID: profile.id)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(settings.name(of: profile))
                                Text(summary(profile)).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Button(settings.t("family.add")) { isAdding = true }
                } header: {
                    Text(settings.t("family.title"))
                } footer: {
                    Text(settings.t("family.note"))
                }
                Section {
                    Button(settings.t("settings.clear"), role: .destructive) { isConfirmingClear = true }
                } footer: {
                    Text(settings.t("settings.clearNote"))
                }
                Section(settings.t("settings.about")) {
                    Group {
                        Text(settings.t("result.disclaimer"))
                        Text(settings.t("result.unreviewed"))
                        Text(settings.t("settings.privacy"))
                        Text(settings.t("settings.data"))
                        Link("Open Food Facts", destination: AppConfig.productDatabase)
                        Link(settings.t("settings.privacyPage"), destination: AppConfig.privacyPage)
                        Link(settings.t("settings.support"), destination: AppConfig.supportPage)
                    }
                    .font(.subheadline)
                }
            }
            .navigationTitle(settings.t("tab.settings"))
            .alert(settings.t("family.add"), isPresented: $isAdding) {
                TextField(settings.t("family.name"), text: $newName)
                Button(settings.t("common.cancel"), role: .cancel) { newName = "" }
                Button(settings.t("common.done")) { addPerson() }
            }
            .confirmationDialog(settings.t("settings.clear"), isPresented: $isConfirmingClear, titleVisibility: .visible) {
                Button(settings.t("settings.clear"), role: .destructive) { history.clear() }
                Button(settings.t("common.cancel"), role: .cancel) {}
            } message: {
                Text(settings.t("settings.clearNote"))
            }
        }
    }

    private func summary(_ profile: Profile) -> String {
        if profile.needs.isEmpty { return settings.t("family.noAlerts") }
        return DietNeed.allCases.filter(profile.needs.contains).map { settings.t("need." + $0.rawValue) }.formatted(.list(type: .and).locale(settings.locale))
    }

    private func addPerson() {
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        newName = ""
        if !name.isEmpty { settings.profiles.append(Profile(name: name)) }
    }
}

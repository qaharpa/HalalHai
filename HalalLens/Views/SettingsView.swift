import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var history: HistoryStore
    @State private var isConfirmingClear = false
    @State private var isAdding = false
    @State private var newName = ""
    @State private var isWriting = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(settings.t("settings.language"), selection: $settings.language) {
                        ForEach(AppLanguage.allCases) { Text($0.name).tag($0) }
                    }
                }
                Section(settings.t("theme.title")) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                        ForEach(AppTheme.allCases) { swatch($0) }
                    }
                    .padding(.vertical, 6)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(settings.t("theme.colour"))
                    Picker(settings.t("theme.title"), selection: $settings.mode) {
                        ForEach(AppMode.allCases) { Text(settings.t("theme." + $0.rawValue)).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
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
                        // On the button itself, because an iPad shows the question beside it.
                        .confirmationDialog(settings.t("settings.clear"), isPresented: $isConfirmingClear, titleVisibility: .visible) {
                            Button(settings.t("settings.clear"), role: .destructive) { history.clear() }
                            Button(settings.t("common.cancel"), role: .cancel) {}
                        } message: {
                            Text(settings.t("settings.clearNote"))
                        }
                } footer: {
                    Text(settings.t("settings.clearNote"))
                }
                Section(settings.t("feedback.title")) {
                    Button(settings.t("feedback.open")) { isWriting = true }
                }
                Section(settings.t("settings.about")) {
                    Group {
                        Text(settings.t("result.disclaimer"))
                        Text(settings.t("result.unreviewed"))
                        Text(settings.t("beauty.unreviewed"))
                        Text(settings.t("settings.privacy") + " " + settings.t("feedback.privacyApp"))
                        Text(settings.t("settings.data"))
                        Link("Open Food Facts", destination: AppConfig.productDatabase)
                        Link("Open Beauty Facts", destination: AppConfig.beautyDatabase)
                        Link(settings.t("settings.privacyPage"), destination: AppConfig.privacyPage)
                        Link(settings.t("settings.support"), destination: AppConfig.supportPage)
                    }
                    .font(.subheadline)
                }
            }
            .readableWidth()
            .navigationTitle(settings.t("tab.settings"))
            #if DEBUG
            .task { if UserDefaults.standard.bool(forKey: "demoFeedback") { isWriting = true } }
            #endif
            .sheet(isPresented: $isWriting) {
                FeedbackView(record: nil).environmentObject(settings).localized(settings)
            }
            .alert(settings.t("family.add"), isPresented: $isAdding) {
                TextField(settings.t("family.name"), text: $newName)
                Button(settings.t("common.cancel"), role: .cancel) { newName = "" }
                Button(settings.t("common.done")) { addPerson() }
            }
        }
    }

    private func swatch(_ theme: AppTheme) -> some View {
        let isChosen = settings.theme == theme
        return Button { settings.theme = theme } label: {
            HStack(spacing: 6) {
                if isChosen { Image(systemName: "checkmark").font(.footnote.bold()) }
                Text(settings.t("theme." + theme.rawValue)).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(Color(uiColor: UIColor(hex: theme.deep)), in: RoundedRectangle(cornerRadius: 12))
            .overlay { if isChosen { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary, lineWidth: 2.5) } }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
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

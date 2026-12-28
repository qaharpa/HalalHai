import SwiftUI

/// Name and alerts for one member of the family.
struct ProfileEditor: View {
    let profileID: UUID
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    /// Looks the profile up each time, so removing it can't leave a stale position behind.
    private var profile: Binding<Profile> {
        Binding(
            get: { settings.profiles.first { $0.id == profileID } ?? Profile() },
            set: { changed in
                if let index = settings.profiles.firstIndex(where: { $0.id == profileID }) { settings.profiles[index] = changed }
            })
    }

    var body: some View {
        Form {
            Section {
                TextField(settings.t("family.name"), text: profile.name)
            }
            Section(settings.t("settings.diet")) {
                toggle(.vegetarian)
                toggle(.vegan)
            }
            Section {
                ForEach(DietNeed.allergens) { toggle($0) }
            } header: {
                Text(settings.t("settings.allergies"))
            } footer: {
                Text(settings.t("settings.alertsNote"))
            }
            if settings.profiles.count > 1 {
                Section {
                    Button(settings.t("family.delete"), role: .destructive) {
                        dismiss()
                        settings.profiles.removeAll { $0.id == profileID }
                    }
                }
            }
        }
        .readableWidth()
        .navigationTitle(settings.name(of: profile.wrappedValue))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func toggle(_ need: DietNeed) -> some View {
        Toggle(settings.t("need." + need.rawValue), isOn: Binding(
            get: { profile.wrappedValue.needs.contains(need) },
            set: { isOn in
                if isOn { profile.wrappedValue.needs.insert(need) } else { profile.wrappedValue.needs.remove(need) }
            }))
    }
}

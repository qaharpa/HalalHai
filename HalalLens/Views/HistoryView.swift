import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var history: HistoryStore
    @State private var showsFavourites = false
    @State private var query = ""
    @State private var opened: ScanRecord?

    private var shown: [ScanRecord] {
        history.records.filter { record in
            (!showsFavourites || record.isFavourite)
                && (query.isEmpty || title(record).localizedCaseInsensitiveContains(query)
                    || (record.input.brand ?? "").localizedCaseInsensitiveContains(query))
        }
    }

    var body: some View {
        NavigationStack {
            List {
                // In its own section, so the list below keeps its rounded corners.
                Section {
                    Picker("", selection: $showsFavourites) {
                        Text(settings.t("history.all")).tag(false)
                        Text(settings.t("history.favourites")).tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                if shown.isEmpty, query.isEmpty {
                    Text(settings.t(showsFavourites ? "history.emptyFavourites" : "history.empty"))
                        .foregroundStyle(.secondary)
                }
                ForEach(shown) { record in
                    Button { opened = record } label: { row(record) }
                        .swipeActions {
                            Button(settings.t("common.delete"), role: .destructive) { history.delete(record.id) }
                        }
                }
            }
            .listSectionSpacing(.compact)
            .readableWidth()
            .navigationTitle(settings.t("tab.history"))
            .searchable(text: $query, prompt: settings.t("history.search"))
            .overlay { if shown.isEmpty, !query.isEmpty { ContentUnavailableView.search(text: query) } }
        }
        #if DEBUG
        .task { if UserDefaults.standard.bool(forKey: "demoOpen") { opened = history.records.first }
            if UserDefaults.standard.bool(forKey: "demoBeauty") { opened = history.records.first { $0.input.isBeauty } } }
        #endif
        .sheet(item: $opened) { record in
            ResultView(recordID: record.id)
                .environmentObject(settings)
                .environmentObject(history)
                .localized(settings)
        }
    }

    private func title(_ record: ScanRecord) -> String {
        record.input.productName ?? settings.t("history.untitled." + record.input.source.rawValue)
    }

    private func row(_ record: ScanRecord) -> some View {
        let status = record.verdict.status
        return HStack(spacing: 12) {
            StatusSeal(status: status, size: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text(title(record)).foregroundStyle(Color.primary).lineLimit(2)
                HStack(spacing: 8) {
                    Text(settings.t(status.titleKey)).foregroundStyle(status.color)
                    Text(record.date, format: .dateTime.day().month().hour().minute()).foregroundStyle(Color.secondary)
                }
                .font(.subheadline)
            }
            Spacer(minLength: 0)
            if record.isFavourite {
                Image(systemName: "heart.fill")
                    .foregroundStyle(Theme.brand)
                    .accessibilityLabel(settings.t("history.favourites"))
            }
        }
    }
}

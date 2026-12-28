import SwiftUI

struct ResultView: View {
    let recordID: UUID

    @EnvironmentObject private var history: HistoryStore

    var body: some View {
        if let record = history.record(recordID) {
            ResultContent(record: record)
        }
    }
}

private struct ResultContent: View {
    private enum Search: Equatable { case idle, loading, done([Alternative]), failed(String) }

    let record: ScanRecord
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var history: HistoryStore
    @Environment(\.dismiss) private var dismiss
    @State private var isEditing = false
    @State private var isWriting = false
    @State private var search = Search.idle

    var body: some View {
        let verdict = record.verdict
        NavigationStack {
            List {
                header(verdict)
                product
                alerts
                findings(verdict)
                if verdict.status != .halal, !record.input.isBeauty, record.input.categories.isEmpty == false { alternatives }
                ingredients
                if record.input.source != .barcode { kindPicker }
                Section {
                    Button(settings.t("feedback.wrong")) { isWriting = true }
                } footer: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(settings.t(record.input.isBeauty ? "beauty.unreviewed" : "result.unreviewed")).bold()
                        Text(settings.t("result.disclaimer"))
                    }
                }
            }
            .readableWidth()
            .navigationTitle(settings.t("result.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(settings.t("common.done")) { dismiss() }
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    ShareLink(item: shareText(verdict)) { Image(systemName: "square.and.arrow.up") }
                        .accessibilityLabel(settings.t("result.share"))
                    Button { history.update(record.id) { $0.isFavourite.toggle() } } label: {
                        Image(systemName: record.isFavourite ? "heart.fill" : "heart")
                    }
                    .accessibilityLabel(settings.t(record.isFavourite ? "result.unfavourite" : "result.favourite"))
                }
            }
        }
        .tint(Theme.brand)
        .sheet(isPresented: $isWriting) {
            FeedbackView(record: record).environmentObject(settings).localized(settings)
        }
        .sheet(isPresented: $isEditing) {
            IngredientsEditor(text: TextTools.withoutMarks(record.input.ingredients ?? "")) { text in
                history.update(record.id) {
                    $0.input.ingredients = text
                    $0.input.readable = true
                    $0.input.languageSupported = LanguageCheck.isSupported(text)
                }
                isEditing = false
            }
            .environmentObject(settings)
            .localized(settings)
        }
    }

    // MARK: - Sections

    /// The app guesses from the names on the label, so the person can correct it.
    private var kindPicker: some View {
        Section(settings.t("beauty.checkedAs")) {
            Picker(settings.t("beauty.checkedAs"), selection: Binding(
                get: { record.input.kind ?? .food },
                set: { kind in history.update(record.id) { $0.input.kind = kind } }
            )) {
                ForEach(ItemKind.allCases, id: \.self) { Text(settings.t("beauty." + $0.rawValue)).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }

    private func header(_ verdict: Verdict) -> some View {
        Section {
            VStack(spacing: 12) {
                StatusSeal(status: verdict.status, size: 128)
                Text(settings.t(verdict.status.titleKey))
                    .font(.largeTitle.bold())
                    .foregroundStyle(verdict.status.color)
                Text(settings.t(verdict.summaryKey))
                    .multilineTextAlignment(.center)
                if verdict.summaryKey == "summary.clean", record.input.source == .label {
                    Text(settings.t("result.wholeList"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .listRowBackground(Color.clear)
        }
    }

    @ViewBuilder private var product: some View {
        let input = record.input
        if input.productName != nil || input.imageURL != nil {
            Section {
                HStack(spacing: 12) {
                    if let url = input.imageURL.flatMap(URL.init(string:)) {
                        ProductImage(url: url, size: 64)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(input.productName ?? input.code ?? "").font(.headline)
                        if let brand = input.brand { Text(brand).foregroundStyle(.secondary) }
                    }
                }
            }
        } else if let guess = input.visualGuess, settings.language == .en {
            Section { LabeledContent(settings.t("result.looksLike"), value: guess.label.capitalized) }
        }
    }

    @ViewBuilder private var alerts: some View {
        // Allergens have Latin names on cosmetics, so saying "none found" there would be unsafe.
        if record.input.isBeauty {
            if settings.profiles.contains(where: { !$0.needs.isEmpty }) {
                Section(settings.t("alerts.title")) { Text(settings.t("beauty.noAlerts")).font(.subheadline) }
            }
        } else {
            foodAlerts
        }
    }

    @ViewBuilder private var foodAlerts: some View {
        ForEach(settings.profiles.filter { !$0.needs.isEmpty }) { profile in
            let found = DietChecker.alerts(for: record.input, needs: profile.needs)
            Section(settings.profiles.count > 1 ? settings.name(of: profile) : settings.t("alerts.title")) {
                ForEach(found) { alert in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle((alert.isTrace ? HalalStatus.doubtful : HalalStatus.haram).color)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(settings.t("need." + alert.need.rawValue)).font(.headline)
                            Text(detail(alert)).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
                if found.isEmpty {
                    let hasData = record.input.ingredients != nil
                    Text(settings.t(hasData ? "alerts.none" : "alerts.noData")).font(.subheadline)
                }
            }
        }
    }

    private func detail(_ alert: DietAlert) -> String {
        let isDiet = alert.need == .vegetarian || alert.need == .vegan
        let word = settings.t(isDiet ? "alerts.notSuitable" : (alert.isTrace ? "alerts.traces" : "alerts.contains"))
        return alert.term.isEmpty ? word : "\(word): \(alert.term)"
    }

    @ViewBuilder private func findings(_ verdict: Verdict) -> some View {
        let main = verdict.findings.filter { $0.level != .note }
        let notes = verdict.findings.filter { $0.level == .note }
        if !main.isEmpty {
            Section(settings.t("result.why")) { ForEach(main) { row($0) } }
        }
        if !notes.isEmpty {
            Section(settings.t("result.notes")) { ForEach(notes) { row($0) } }
        }
    }

    private func row(_ finding: Finding) -> some View {
        let status: HalalStatus = finding.level == .haram ? .haram : (finding.level == .doubtful ? .doubtful : .unknown)
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: status.symbol + ".circle.fill")
                .foregroundStyle(status.color)
                .accessibilityLabel(finding.level == .note ? "" : settings.t(status.titleKey))
            VStack(alignment: .leading, spacing: 2) {
                Text(finding.term.prefix(1).uppercased() + finding.term.dropFirst()).font(.headline)
                Text(settings.t(finding.reasonKey)).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var alternatives: some View {
        Section(settings.t("alt.title")) {
            switch search {
            case .idle:
                Button(settings.t("alt.find")) { findAlternatives() }
            case .loading:
                ProgressView().frame(maxWidth: .infinity)
            case .failed(let key):
                Text(settings.t(key)).font(.subheadline)
                Button(settings.t("alt.find")) { findAlternatives() }
            case .done(let items):
                if items.isEmpty { Text(settings.t("alt.none")).font(.subheadline) }
                ForEach(items) { item in
                    Link(destination: item.page) {
                        HStack(spacing: 12) {
                            ProductImage(url: item.imageURL)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name).foregroundStyle(.primary)
                                if let brand = item.brand { Text(brand).font(.subheadline).foregroundStyle(.secondary) }
                                if item.isLocal { Text(settings.t("alt.local")).font(.subheadline).foregroundStyle(Theme.brand) }
                            }
                        }
                    }
                }
            }
        }
    }

    private func findAlternatives() {
        search = .loading
        Task {
            do {
                search = .done(try await ProductService().alternatives(to: record.input))
            } catch {
                // "Not found" here would mean the search itself is unavailable.
                search = .failed((error as? LookupError) == .offline ? "error.offline" : "error.server")
            }
        }
    }

    @ViewBuilder private var ingredients: some View {
        // Scans saved by older versions still have the marks.
        if let text = record.input.ingredients.map(TextTools.withoutMarks) {
            Section(settings.t("result.ingredients")) {
                Text(text).font(.callout).textSelection(.enabled)
                Button(settings.t("result.edit")) { isEditing = true }
            }
        } else {
            if let text = record.input.packText {
                Section(settings.t("result.packText")) { Text(text).font(.callout).textSelection(.enabled) }
            }
            Section { Button(settings.t("type.title")) { isEditing = true } }
        }
    }

    private func shareText(_ verdict: Verdict) -> String {
        var lines = [settings.t(verdict.status.titleKey) + ": " + settings.t(verdict.summaryKey)]
        if let name = record.input.productName { lines.insert(name, at: 0) }
        lines += verdict.findings.filter { $0.level != .note }.map { "• \($0.term): \(settings.t($0.reasonKey))" }
        lines.append(settings.t(record.input.isBeauty ? "beauty.unreviewed" : "result.unreviewed"))
        lines.append(settings.t("result.disclaimer"))
        return lines.joined(separator: "\n")
    }
}

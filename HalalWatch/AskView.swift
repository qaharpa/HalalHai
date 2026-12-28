import SwiftUI

struct AskView: View {
    @EnvironmentObject private var store: WatchStore
    @State private var path: [String] = []

    private static let often = ["E120", "E441", "E471", "E904", "E920"]

    var body: some View {
        NavigationStack(path: $path) {
            List {
                // The watch opens its own input screen, often on the keyboard, so say where speaking starts.
                Section {
                    TextFieldLink(prompt: Text(store.t("watch.ask"))) {
                        Label(store.t("watch.ask"), systemImage: "magnifyingglass")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    } onSubmit: { check($0) }
                        .listRowBackground(RoundedRectangle(cornerRadius: 14).fill(Brand.blue))
                } footer: {
                    Text(store.t("watch.mic"))
                }
                if !store.recent.isEmpty {
                    Section(store.t("watch.recent")) { ForEach(store.recent.prefix(4), id: \.self) { row($0) } }
                }
                Section(store.t("watch.quick")) { ForEach(Self.often, id: \.self) { row($0) } }
                Section {
                    Picker(store.t("settings.language"), selection: $store.language) {
                        ForEach(AppLanguage.allCases) { Text($0.name).tag($0) }
                    }
                } footer: {
                    Text([store.t("watch.note"), store.t("result.disclaimer"), store.t("result.unreviewed")].joined(separator: "\n\n"))
                }
            }
            .environment(\.layoutDirection, store.direction)
            .id(rebuild)  // As in the iPhone app: a list that changes direction while it is open is built again.
            .navigationTitle(store.t("app.name"))
            .navigationDestination(for: String.self) { AnswerView(text: $0) }
        }
        #if DEBUG
        // Used by the cloud build to take pictures. Not included in App Store builds.
        .onAppear { if let words = UserDefaults.standard.string(forKey: "demoText") { check(words) }
            for (step, code) in (UserDefaults.standard.string(forKey: "demoSwitch") ?? "").split(separator: ",").enumerated() {
                guard let next = AppLanguage(rawValue: String(code)) else { continue }
                DispatchQueue.main.asyncAfter(deadline: .now() + 3 * Double(step + 1)) { store.language = next }
            }
        }
        #endif
    }

    private var rebuild: Bool {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "demoOldSwitch") { return false }
        #endif
        return store.language.isRightToLeft
    }

    private func row(_ text: String) -> some View {
        NavigationLink(value: text) {
            HStack(spacing: 10) {
                WatchSeal(status: WatchAnswer(text).status, size: 26)
                Text(text).lineLimit(2)
            }
        }
    }

    private func check(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        store.remember(text)
        path = [text]
    }
}

struct AnswerView: View {
    let text: String
    @EnvironmentObject private var store: WatchStore

    var body: some View {
        let answer = WatchAnswer(text)
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    WatchSeal(status: answer.status, size: 54)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(store.t(answer.titleKey)).font(.title3.bold()).foregroundStyle(answer.status.watchColor)
                        Text(text).font(.headline).lineLimit(3)
                    }
                }
                .accessibilityElement(children: .combine)
                ForEach(answer.findings) { finding in
                    VStack(alignment: .leading, spacing: 2) {
                        if finding.term.caseInsensitiveCompare(text) != .orderedSame {
                            Text(finding.term.prefix(1).uppercased() + finding.term.dropFirst()).font(.headline)
                        }
                        Text(store.t(finding.reasonKey)).font(.footnote)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(.white.opacity(0.13), in: RoundedRectangle(cornerRadius: 12))
                }
                if let key = answer.textKey { Text(store.t(key)).font(.footnote).foregroundStyle(.secondary) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
        }
        .environment(\.layoutDirection, store.direction)
        .navigationTitle(store.t("result.title"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct WatchSeal: View {
    var status: HalalStatus
    var size: CGFloat

    var body: some View {
        KhatamStar()
            .fill(status.watchSeal)
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: status.watchSymbol)
                    .font(.system(size: size * 0.38, weight: .bold))
                    .foregroundStyle(.white)
                    // The marks must not flip in Arabic and Urdu.
                    .environment(\.layoutDirection, .leftToRight)
            }
            .accessibilityHidden(true)
    }
}

enum Brand {
    static let blue = colour(0x2B57B5)
    static func colour(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

extension HalalStatus {
    var watchSymbol: String {
        switch self {
        case .halal: return "checkmark"
        case .haram: return "xmark"
        case .doubtful: return "exclamationmark"
        case .unknown: return "questionmark"
        }
    }
    var watchSeal: Color {
        switch self {
        case .halal: return Brand.colour(0x1C7143)
        case .haram: return Brand.colour(0xB3261E)
        case .doubtful: return Brand.colour(0x9A5B00)
        case .unknown: return Brand.colour(0x525D6B)
        }
    }
    /// Text on the watch's black background.
    var watchColor: Color {
        switch self {
        case .halal: return Brand.colour(0x63CE92)
        case .haram: return Brand.colour(0xFF9187)
        case .doubtful: return Brand.colour(0xF2B85C)
        case .unknown: return Brand.colour(0xAEB9C7)
        }
    }
}

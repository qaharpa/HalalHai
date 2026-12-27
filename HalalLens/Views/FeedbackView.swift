import SwiftUI

/// A short form that reaches the app's owner by email. `record` is the scan it is about, if any.
struct FeedbackView: View {
    private struct Notice { var titleKey: String; var textKey: String; var closes = false }
    private static let kinds = ["result", "problem", "idea", "other"]

    let record: ScanRecord?
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss
    @State private var kind: String
    @State private var message = ""
    @State private var email = ""
    @State private var includesDetails = true
    @State private var isSending = false
    @State private var notice: Notice?

    init(record: ScanRecord?) {
        self.record = record
        _kind = State(initialValue: record == nil ? "idea" : "result")
    }

    private var written: String { message.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var address: String { email.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canSend: Bool {
        written.count >= 3 && !isSending && (address.isEmpty || address.range(of: "^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", options: .regularExpression) != nil)
    }

    /// Written in English, whatever the app's language, because the app's owner reads it.
    private var details: String? {
        guard let record else { return nil }
        let input = record.input, verdict = record.verdict
        let rows: [(String, String?)] = [
            ("Checked as", input.isBeauty ? "cosmetics" : "food"), ("Product", input.productName), ("Brand", input.brand), ("Barcode", input.code),
            ("Checked by", input.source.rawValue), ("Result", verdict.status.rawValue),
            ("Flagged", verdict.findings.filter { $0.level != .note }.map(\.term).joined(separator: ", ")),
            ("Ingredients", input.ingredients ?? input.packText),
        ]
        return String(rows.compactMap { name, value in value.flatMap { $0.isEmpty ? nil : "\(name): \($0)" } }.joined(separator: "\n").prefix(4000))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(settings.t("feedback.kind"), selection: $kind) {
                        ForEach(Self.kinds, id: \.self) { Text(settings.t("feedback." + $0)).tag($0) }
                    }
                }
                Section(settings.t("feedback.message")) {
                    TextField(settings.t(record == nil ? "feedback.hint" : "feedback.hintResult"), text: $message, axis: .vertical)
                        .lineLimit(5...12)
                }
                Section {
                    TextField(settings.t("feedback.email"), text: $email)
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } footer: {
                    Text(settings.t("feedback.emailNote"))
                }
                if let details {
                    Section {
                        Toggle(settings.t("feedback.include"), isOn: $includesDetails)
                        if includesDetails {
                            Text(details).font(.footnote).foregroundStyle(.secondary).environment(\.layoutDirection, .leftToRight)
                        }
                    }
                }
                Section {} footer: { Text(settings.t("feedback.privacyApp")) }
            }
            .navigationTitle(settings.t("feedback.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(settings.t("common.cancel")) { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: send) {
                    Text(settings.t(isSending ? "feedback.sending" : "feedback.send")).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(Theme.deep)
                .disabled(!canSend)
                .padding()
            }
            .alert(settings.t(notice?.titleKey ?? "feedback.title"),
                   isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } }),
                   presenting: notice) { shown in
                Button(settings.t("common.ok"), role: .cancel) { if shown.closes { dismiss() } }
            } message: { shown in
                Text(settings.t(shown.textKey))
            }
        }
        .tint(Theme.brand)
        .interactiveDismissDisabled(!written.isEmpty)
    }

    private func send() {
        isSending = true
        Task {
            let outcome = await FeedbackService.send(kind: kind, message: String(written.prefix(3000)), email: address,
                                                     details: includesDetails ? details : nil, language: settings.language.rawValue)
            isSending = false
            switch outcome {
            case .sent: notice = Notice(titleKey: "feedback.sent", textKey: "feedback.thanks", closes: true)
            case .failed: notice = Notice(titleKey: "feedback.failedTitle", textKey: "feedback.failed")
            case .offline: notice = Notice(titleKey: "feedback.failedTitle", textKey: "feedback.offline")
            }
        }
    }
}

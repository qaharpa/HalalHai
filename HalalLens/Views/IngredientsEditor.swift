import SwiftUI

/// Used to type a list by hand, and to correct words the camera misread.
struct IngredientsEditor: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isFocused: Bool
    @State private var text: String
    private let onCheck: (String) -> Void

    init(text: String, onCheck: @escaping (String) -> Void) {
        _text = State(initialValue: text)
        self.onCheck = onCheck
    }

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                TextField(settings.t("type.hint"), text: $text, axis: .vertical)
                    .lineLimit(8...20)
                    .focused($isFocused)
                    .autocorrectionDisabled()
            }
            .navigationTitle(settings.t("type.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(settings.t("common.cancel")) { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button { onCheck(trimmed) } label: {
                    Text(settings.t("type.check")).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(Theme.cobalt)
                .disabled(trimmed.isEmpty)
                .padding()
            }
            .onAppear { isFocused = true }
        }
    }
}

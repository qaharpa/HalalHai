import SwiftUI

/// Takes a code, photo or typed text and produces a saved result.
@MainActor
final class ScanModel: ObservableObject {
    struct Message: Identifiable {
        let id = UUID()
        var titleKey = "error.title"
        var textKey: String
        var website: URL?
    }

    @Published var isChecking = false
    @Published var message: Message?
    @Published var result: ScanRecord?

    private let products = ProductService()
    private var lastCode: String?
    private var lastFinished = Date.distantPast

    /// Called for every barcode the live camera sees.
    func scanned(_ payload: String, history: HistoryStore) {
        guard !isChecking, result == nil, message == nil else { return }
        // Don't reopen the same product straight after its result was closed.
        if payload == lastCode, Date().timeIntervalSince(lastFinished) < 4 { return }
        lastCode = payload
        run { await self.check(code: payload, history: history) }
    }

    func photographed(_ image: UIImage, history: HistoryStore) {
        run { await self.check(image: image, history: history) }
    }

    func typed(_ text: String, history: HistoryStore) {
        var input = CheckInput(source: .typed)
        input.ingredients = text
        input.languageSupported = LanguageCheck.isSupported(text)
        if BeautyChecker.looksLikeBeauty(text) { input.kind = .beauty }
        result = history.add(input)
    }

    func finished() { lastFinished = Date() }

    private func run(_ work: @escaping () async -> Void) {
        guard !isChecking else { return }
        isChecking = true
        Task {
            await work()
            isChecking = false
        }
    }

    private func check(code payload: String, history: HistoryStore) async {
        switch CodeParser.parse(payload) {
        case .product(let code):
            do {
                result = history.add(try await products.product(code: code))
            } catch {
                message = Message(textKey: (error as? LookupError ?? .server).messageKey)
            }
        case .website(let url):
            message = Message(textKey: "qr.website", website: url)
        case .unusable:
            message = Message(textKey: "qr.unusable")
        }
    }

    /// The pack in hand is the best evidence, so a readable ingredient list comes first,
    /// then a barcode, then other words on the pack, then what the food looks like.
    private func check(image: UIImage, history: HistoryStore) async {
        let contents = await PhotoReader.read(image)
        let code = contents.codes.lazy.compactMap { payload -> String? in
            if case .product(let code) = CodeParser.parse(payload) { return code }
            return nil
        }.first

        if TextTools.looksLikeIngredients(contents.text) {
            var input = CheckInput(source: .label)
            // Use the database for the name and picture when the barcode is in the photo too.
            if let code, let product = try? await products.product(code: code) {
                input = product
                input.source = .label
            }
            input.ingredients = contents.text
            input.readable = contents.textConfidence >= 0.4
            input.languageSupported = LanguageCheck.isSupported(contents.text)
            if BeautyChecker.looksLikeBeauty(contents.text) { input.kind = .beauty }
            result = history.add(input)
            return
        }
        if let code {
            await check(code: code, history: history)
            return
        }
        if contents.guess == nil, contents.text.filter(\.isLetter).count < 3 {
            message = Message(textKey: contents.codes.isEmpty ? "error.photo" : "qr.website",
                              website: contents.codes.lazy.compactMap { payload -> URL? in
                                  if case .website(let url) = CodeParser.parse(payload) { return url }
                                  return nil
                              }.first)
            return
        }
        var input = CheckInput(source: .photo)
        input.packText = contents.text.isEmpty ? nil : contents.text
        // Packaging shows pictures of fruit, so a "plain plant" guess only counts without pack text.
        if let guess = contents.guess {
            input.visualGuess = (guess.kind == .plant && !contents.text.isEmpty) ? VisualGuess(label: guess.label, kind: .otherFood) : guess
        }
        result = history.add(input)
    }
}

import Foundation

/// The four answers the app can give.
enum HalalStatus: String, Codable, CaseIterable {
    case halal, haram, doubtful, unknown
}

/// Where the information came from.
enum CheckSource: String, Codable {
    case barcode, label, photo, typed
}

/// Food and cosmetics have their own rules.
enum ItemKind: String, Codable, CaseIterable {
    case food, beauty
}

/// Everything we know about an item. It is saved in the history, and the verdict is
/// worked out again each time it is shown, so old scans benefit from improved rules.
struct CheckInput: Codable, Equatable {
    var source: CheckSource
    var code: String?
    var productName: String?
    var brand: String?
    var imageURL: String?
    /// Ingredient list, from the product database, a photo, or typed in.
    var ingredients: String?
    /// Other words seen on the pack when no ingredient list was found.
    var packText: String?
    var categories: [String] = []
    var additives: [String] = []
    var allergens: [String] = []
    var traces: [String] = []
    /// The database lists the product as halal-certified.
    var certifiedHalal = false
    /// False when the photo was too blurry to trust.
    var readable = true
    /// False when the text is in a language the rules do not cover.
    var languageSupported = true
    /// What the photo looks like, for example "bacon".
    var visualGuess: VisualGuess?
    /// Empty for food, and for scans saved before cosmetics could be checked.
    var kind: ItemKind?
    /// The database lists the product as vegan.
    var vegan: Bool?

    var isBeauty: Bool { kind == .beauty }
    var verdict: Verdict { isBeauty ? BeautyChecker.analyze(self) : HalalAnalyzer.analyze(self) }

    init(source: CheckSource) { self.source = source }
}

struct VisualGuess: Codable, Equatable {
    enum Kind: String, Codable { case pork, alcohol, meat, plant, seafood, otherFood }
    var label: String
    var kind: Kind
}

/// One ingredient that affected the verdict. `note` findings are shown for information only.
struct Finding: Equatable, Identifiable {
    enum Level: Int { case note, doubtful, haram }
    var level: Level
    var term: String
    /// Key of the explanation in Strings.json, for example "reason.gelatine".
    var reasonKey: String
    var id: String { reasonKey + "|" + term }
}

struct Verdict: Equatable {
    var status: HalalStatus
    /// Key of the one-sentence summary in Strings.json.
    var summaryKey: String
    var findings: [Finding]
}

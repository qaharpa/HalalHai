import Combine
import Foundation

struct ScanRecord: Codable, Identifiable, Equatable {
    var id = UUID()
    var date = Date()
    var isFavourite = false
    var input: CheckInput

    var verdict: Verdict { input.verdict }
}

/// Saves scans in a file on the phone. Nothing is sent anywhere.
@MainActor
final class HistoryStore: ObservableObject {
    @Published private(set) var records: [ScanRecord] = []
    private let limit = 500
    private let file: URL

    init() {
        let folder = URL.applicationSupportDirectory
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        file = folder.appendingPathComponent("history.json")
        if let data = try? Data(contentsOf: file), let saved = try? JSONDecoder().decode([ScanRecord].self, from: data) {
            records = saved
        }
    }

    func record(_ id: UUID) -> ScanRecord? { records.first { $0.id == id } }

    /// Adds a scan. Scanning the same barcode again moves it to the top and keeps it a favourite.
    @discardableResult
    func add(_ input: CheckInput) -> ScanRecord {
        var record = ScanRecord(input: input)
        if let code = input.code, let old = records.firstIndex(where: { $0.input.code == code }) {
            record.isFavourite = records[old].isFavourite
            records.remove(at: old)
        }
        records.insert(record, at: 0)
        while records.count > limit, let oldest = records.lastIndex(where: { !$0.isFavourite }) { records.remove(at: oldest) }
        save()
        return record
    }

    func update(_ id: UUID, _ change: (inout ScanRecord) -> Void) {
        guard let index = records.firstIndex(where: { $0.id == id }) else { return }
        change(&records[index])
        save()
    }

    func delete(_ id: UUID) {
        records.removeAll { $0.id == id }
        save()
    }

    func clear() {
        records.removeAll { !$0.isFavourite }
        save()
    }

    #if DEBUG
    func addSamples() {
        let samples = [("Fruit muesli", "Oats, raisins, almonds, honey, salt"),
                       ("Smoky crisps", "Potatoes, sunflower oil, bacon, salt"),
                       ("Party gummies", "Glucose syrup, sugar, gelatine, citric acid, colour (120), emulsifier (471)")]
        var cream = CheckInput(source: .label)
        cream.productName = "Day cream"
        cream.ingredients = "Aqua, Glycerin, Cetearyl Alcohol, Hydrolyzed Collagen, Dimethicone, Phenoxyethanol, Carmine, Parfum"
        cream.kind = .beauty
        add(cream)
        for (name, ingredients) in samples {
            var input = CheckInput(source: .typed)
            input.productName = name
            input.ingredients = ingredients
            add(input)
        }
    }
    #endif

    private func save() {
        guard let data = try? JSONEncoder().encode(records) else { return }
        try? data.write(to: file, options: .atomic)
    }
}

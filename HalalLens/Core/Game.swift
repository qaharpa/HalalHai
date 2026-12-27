import Foundation

/// "Halal Hai? The Game": example foods to sort into halal, doubtful and haram.
/// Resources/Game.json is written by web/tools/export-game.mjs. The answers are worked out here by the
/// scanner's own rules, so the game and the scanner can never disagree.
struct GameFood: Decodable, Equatable {
    var picture: String
    var name: [String: String]
    var ingredients: [[String: String]]

    var answer: HalalStatus {
        Self.ask(ingredients.compactMap { $0["en"] }.joined(separator: ", ")).status
    }

    struct Reason {
        var name: [String: String]
        var level: Finding.Level
        var reasonKey: String
    }

    /// The ingredients that decide it, each with the scanner's own reason.
    var reasons: [Reason] {
        ingredients.compactMap { item in
            guard let finding = Self.ask(item["en"] ?? "").findings.first(where: { $0.level != .note }) else { return nil }
            return Reason(name: item, level: finding.level, reasonKey: finding.reasonKey)
        }
    }

    private static func ask(_ text: String) -> Verdict {
        var input = CheckInput(source: .typed)
        input.ingredients = text
        return HalalAnalyzer.analyze(input)
    }
}

enum Game {
    static let roundLength = 10

    static func foods(from data: Data) throws -> [GameFood] {
        try JSONDecoder().decode([GameFood].self, from: data)
    }

    /// Ten foods with a fair mix of answers. Foods from the last round are used only if there aren't enough others.
    static func newRound(from foods: [GameFood], last: [GameFood]) -> [GameFood] {
        func pick(_ answer: HalalStatus, _ count: Int) -> [GameFood] {
            let all = foods.filter { $0.answer == answer }.shuffled()
            return Array((all.filter { !last.contains($0) } + all.filter { last.contains($0) }).prefix(count))
        }
        return (pick(.halal, 4) + pick(.doubtful, 3) + pick(.haram, 3)).shuffled()
    }
}

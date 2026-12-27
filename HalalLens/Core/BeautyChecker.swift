import Foundation

/// Checks skin care, make-up, perfume and toiletries. These rules are separate from the food rules on purpose:
/// the ingredients have different names, and rulings on things that aren't eaten can differ.
/// They have not been reviewed by a scholar yet. The same checks are in web/src/beauty.js.
enum BeautyChecker {
    /// Two names only found on cosmetics is enough. Food is the default, because its rules are stricter.
    static func looksLikeBeauty(_ raw: String?) -> Bool {
        let text = TextTools.normalize(raw ?? "")
        // Perfume labels can be very short, such as "Alcohol, Fragrance, Water".
        return kinds(BeautyRules.onlyBeauty, text) >= 2 || isOral(text) || (has(BeautyRules.perfume, text) && has(drinkingAlcohol, text))
    }

    /// Can the names on this list be recognised at all? If not, nothing can be said about it.
    static func isBeautyList(_ raw: String) -> Bool {
        let text = TextTools.normalize(raw)
        let only = kinds(BeautyRules.onlyBeauty, text) + (has(BeautyRules.perfume, text) && !has(parfum, text) ? 1 : 0) + (isOral(text) ? 1 : 0)
        let common = kinds(BeautyRules.alsoCommon, text)
        let parts = Double(text.split(whereSeparator: { ",،;•·".contains($0) }).filter { has(twoLetters, String($0)) }.count)
        return (only >= 1 && Double(only + common) >= max(1, parts / 4)) || (common >= 2 && Double(common) >= parts / 3)
    }

    static func analyze(_ input: CheckInput) -> Verdict {
        let ingredients = filled(input.ingredients)
        let other = [input.productName, input.packText].compactMap(filled).joined(separator: " . ")
        let everything = TextTools.normalize((ingredients ?? "") + " . " + other), whole = everything as NSString
        let isVegan = input.vegan == true || TextTools.matches(BeautyRules.vegan, in: everything).contains { range in
            let end = range.location + range.length
            return !TextTools.isNegated(range, in: everything)
                && whole.substring(from: end).range(of: "^\\s*(?:collagen|keratin)", options: .regularExpression) == nil
        }

        var found: [Finding] = []
        for (text, isList) in [(TextTools.normalize(ingredients ?? ""), true), (TextTools.normalize(other), false)] {
            for rule in BeautyRules.all where isList || rule.level != .note {
                let searchable = rule.except.map { TextTools.mask($0, in: text) } ?? text
                for range in TextTools.matches(rule.terms, in: searchable) where !TextTools.isNegated(range, in: text) {
                    let term = (text as NSString).substring(with: range).trimmingCharacters(in: .whitespaces)
                    found.append(rule.isAnimal && isVegan ? Finding(level: .note, term: term, reasonKey: "beauty.vegan")
                                                          : Finding(level: rule.level, term: term, reasonKey: rule.reasonKey))
                }
            }
        }
        var seen = Set<String>()
        let findings = [Finding.Level.haram, .doubtful, .note].flatMap { level in found.filter { $0.level == level } }.filter { seen.insert($0.id).inserted }

        func verdict(_ status: HalalStatus, _ key: String) -> Verdict { Verdict(status: status, summaryKey: key, findings: findings) }
        let certified = input.certifiedHalal || HalalAnalyzer.claimsHalal(other) || HalalAnalyzer.labelLineClaimsHalal(ingredients ?? "")
        if findings.contains(where: { $0.level == .haram }) { return verdict(.haram, certified ? "summary.conflict" : "summary.haram") }
        if HalalAnalyzer.saysNotHalal(other + " . " + (ingredients ?? "")) { return verdict(.haram, "summary.notHalal") }
        if certified {
            return Verdict(status: .halal, summaryKey: input.certifiedHalal ? "summary.certified" : "summary.claim",
                           findings: findings.map { Finding(level: .note, term: $0.term, reasonKey: $0.reasonKey) })
        }
        if findings.contains(where: { $0.level == .doubtful }) { return verdict(.doubtful, "beauty.doubtful") }
        if let ingredients {
            if !input.readable { return verdict(.unknown, "summary.unreadable") }
            return isBeautyList(ingredients) ? verdict(.halal, "summary.clean") : verdict(.unknown, "beauty.unrecognised")
        }
        return verdict(.unknown, input.source == .barcode ? "summary.noIngredients" : "summary.unknown")
    }

    // MARK: - Helpers

    private static let drinkingAlcohol = try! NSRegularExpression(pattern: "(?<!\\p{L})(?:alcohol|ethanol|alcool)(?!\\p{L})")
    private static let parfum = try! NSRegularExpression(pattern: "(?<!\\p{L})parfum(?!\\p{L})")
    private static let twoLetters = try! NSRegularExpression(pattern: "\\p{L}{2}")

    private static func has(_ regex: NSRegularExpression, _ text: String) -> Bool { !TextTools.matches(regex, in: text).isEmpty }
    private static func kinds(_ regex: NSRegularExpression, _ text: String) -> Int {
        Set(TextTools.matches(regex, in: text).map { (text as NSString).substring(with: $0) }).count
    }
    private static func isOral(_ text: String) -> Bool {
        has(BeautyRules.oral, text) || BeautyRules.oralWords.contains { text.contains($0) } || BeautyRules.oralHints.filter { has($0, text) }.count >= 2
    }
    private static func filled(_ s: String?) -> String? {
        guard let t = s?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return nil }
        return t
    }
}

import Foundation

/// Turns what we know about an item into a verdict. It never answers "halal" without evidence.
enum HalalAnalyzer {
    static func analyze(_ input: CheckInput) -> Verdict {
        let ingredients = nonEmpty(input.ingredients)
        let other = [input.productName, input.packText].compactMap(nonEmpty).joined(separator: " . ")

        var findings = scan(ingredients ?? "")
        for f in scan(other) where f.level != .note { findings.append(f) }
        findings += additiveFindings(tags: input.additives)
        for tag in input.categories {
            if let reason = IngredientRules.haramCategories[tag] {
                let name = tag.replacingOccurrences(of: "en:", with: "").replacingOccurrences(of: "-", with: " ")
                findings.append(Finding(level: .haram, term: name, reasonKey: reason))
            }
        }
        findings = tidy(findings)

        let certified = input.certifiedHalal || claimsHalal(other) || labelLineClaimsHalal(ingredients ?? "")

        // 1. Clear haram ingredients win over everything, including a halal claim.
        if findings.contains(where: { $0.level == .haram }) {
            return Verdict(status: .haram, summaryKey: certified ? "summary.conflict" : "summary.haram", findings: findings)
        }
        if saysNotHalal(other + " . " + (ingredients ?? "")) {
            return Verdict(status: .haram, summaryKey: "summary.notHalal", findings: findings)
        }
        // 2. A halal certification settles doubtful sources.
        if certified {
            return Verdict(status: .halal, summaryKey: input.certifiedHalal ? "summary.certified" : "summary.claim",
                           findings: findings.map { Finding(level: .note, term: $0.term, reasonKey: $0.reasonKey) })
        }
        if findings.contains(where: { $0.level == .doubtful }) {
            return Verdict(status: .doubtful, summaryKey: "summary.doubtful", findings: findings)
        }
        // 3. Nothing was flagged. That only means something if we could read the full list.
        if ingredients != nil {
            if !input.readable { return Verdict(status: .unknown, summaryKey: "summary.unreadable", findings: findings) }
            if !input.languageSupported { return Verdict(status: .unknown, summaryKey: "summary.language", findings: findings) }
            return Verdict(status: .halal, summaryKey: "summary.clean", findings: findings)
        }
        // 4. Only a picture to go on.
        if let guess = input.visualGuess { return verdict(for: guess) }
        return Verdict(status: .unknown,
                       summaryKey: input.source == .barcode ? "summary.noIngredients" : "summary.unknown",
                       findings: findings)
    }

    /// A look alone never proves an item is haram: bacon may be turkey, and beer may be alcohol-free.
    private static func verdict(for guess: VisualGuess) -> Verdict {
        switch guess.kind {
        case .pork:      return Verdict(status: .doubtful, summaryKey: "summary.looksPork", findings: [])
        case .alcohol:   return Verdict(status: .doubtful, summaryKey: "summary.looksAlcohol", findings: [])
        case .meat:      return Verdict(status: .doubtful, summaryKey: "summary.looksMeat", findings: [])
        case .plant:     return Verdict(status: .halal, summaryKey: "summary.looksPlant", findings: [])
        case .seafood:   return Verdict(status: .unknown, summaryKey: "summary.looksSeafood", findings: [])
        case .otherFood: return Verdict(status: .unknown, summaryKey: "summary.looksOther", findings: [])
        }
    }

    // MARK: - Finding ingredients

    static func scan(_ raw: String) -> [Finding] {
        let text = TextTools.normalize(raw)
        guard !text.isEmpty else { return [] }
        let traces = TextTools.traceRanges(in: text)
        var found: [Finding] = []

        for rule in IngredientRules.all {
            let searchable = rule.exceptions.map { TextTools.mask($0, in: text) } ?? text
            for range in TextTools.matches(rule.terms, in: searchable) {
                if TextTools.isNegated(range, in: text) { continue }
                if rule.level == .doubtful && isMarkedHalal(range, in: text) { continue }
                let term = (text as NSString).substring(with: range)
                if rule.level == .haram, traces.contains(where: { NSIntersectionRange($0, range).length > 0 }) {
                    found.append(Finding(level: .doubtful, term: term, reasonKey: "reason.traces"))
                } else {
                    found.append(Finding(level: rule.level, term: term, reasonKey: rule.reasonKey))
                }
            }
        }
        return found + additiveFindings(text: text)
    }

    private static func isMarkedHalal(_ range: NSRange, in text: String) -> Bool {
        let start = max(0, range.location - 18)
        let before = (text as NSString).substring(with: NSRange(location: start, length: range.location - start))
        return before.range(of: "(?<!non )(?<!non-)(?<!not )(?:halal|helal)(?: certified)?[\\s-]*$", options: .regularExpression) != nil
    }

    /// "E471", "E 471", "INS 471", and the bare numbers used in Australia: "emulsifier (471)".
    private static func additiveFindings(text: String) -> [Finding] {
        let ns = text as NSString
        var found: [Finding] = []
        func add(_ number: String) {
            if let n = Int(number), let (level, reason) = IngredientRules.additives[n] {
                found.append(Finding(level: level, term: "E\(n)", reasonKey: reason))
            }
        }
        for m in coded.matches(in: text, range: NSRange(location: 0, length: ns.length)) { add(ns.substring(with: m.range(at: 1))) }
        for m in classGroup.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let group = ns.substring(with: m.range(at: 1)) as NSString
            for n in bare.matches(in: group as String, range: NSRange(location: 0, length: group.length)) {
                add(group.substring(with: n.range(at: 1)))
            }
        }
        return found
    }

    private static func additiveFindings(tags: [String]) -> [Finding] {
        additiveFindings(text: tags.map { $0.replacingOccurrences(of: "en:", with: "") }.joined(separator: ", "))
    }

    private static let coded = try! NSRegularExpression(pattern: "(?<![\\p{L}\\p{N}])(?:e|ins)[\\s.-]?(\\d{3,4})(?:[a-i]|i{1,3}|iv|v)?(?![\\p{L}\\p{N}])")
    private static let classGroup = try! NSRegularExpression(
        pattern: "(?:emulsifiers?|colou?rs?|colou?rings?|flavou?r enhancers?|humectants?|glazing agents?|stabili[sz]ers?|thickeners?|anti-?caking agents?|flour treatment agents?|gelling agents?|additives?|food acids?|raising agents?|acidity regulators?|improvers?)[\\s:]*(\\([^)]{0,160}\\)|(?:[(\\[]?\\s*(?:e|ins)?\\s?\\d{3,4}[a-i]?\\s*[)\\]]?(?:\\s*(?:,|&|and|;)\\s*)?)+)")
    private static let bare = try! NSRegularExpression(pattern: "(?<!\\d)(\\d{3,4})(?!\\d)")

    // MARK: - Halal claims on the pack

    private static let claim = TextTools.pattern(for: ["halal", "helal", "حلال"])
    private static let denial = TextTools.pattern(for: ["not halal", "non halal", "haram", "غير حلال", "tidak halal", "non-halal", "pas halal", "nicht halal"])
    /// "Halal gelatine" is about one ingredient, not the whole product.
    private static let partial = try! NSRegularExpression(pattern: "(?:halal|helal)[\\s-]+(?:certified[\\s-]+)?(?:beef|lamb|chicken|gelatine?|meat|turkey|mutton|veal|goat|duck|venison|kangaroo|rabbit|camel|buffalo|quail|ostrich|liver|broth|sausages?|bacon)")

    static func claimsHalal(_ raw: String) -> Bool {
        let text = TextTools.mask(denial, in: TextTools.normalize(raw))
        return TextTools.matches(claim, in: text).contains { !TextTools.isNegated($0, in: text) }
    }

    /// In ingredient text, only a short line of its own counts, such as a logo reading "HALAL CERTIFIED".
    static func labelLineClaimsHalal(_ raw: String) -> Bool {
        raw.components(separatedBy: .newlines).contains { line in
            guard line.split(separator: " ").count <= 5, !line.contains(where: { ",،()[]".contains($0) }) else { return false }
            return claimsHalal(TextTools.mask(partial, in: TextTools.normalize(line)))
        }
    }

    static func saysNotHalal(_ raw: String) -> Bool {
        !TextTools.matches(denial, in: TextTools.normalize(raw)).isEmpty
    }

    // MARK: - Helpers

    private static func nonEmpty(_ s: String?) -> String? {
        guard let t = s?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return nil }
        return t
    }

    /// Removes repeats and puts the most serious first.
    private static func tidy(_ findings: [Finding]) -> [Finding] {
        var seen = Set<String>()
        let unique = findings.sorted { $0.level.rawValue > $1.level.rawValue }.filter { seen.insert($0.id).inserted }
        return unique
    }
}

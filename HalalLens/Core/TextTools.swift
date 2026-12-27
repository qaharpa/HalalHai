import Foundation

/// Shared text clean-up and word matching.
enum TextTools {
    /// Open Food Facts marks allergens with underscores: "_Soy_ protein". People shouldn't see them, and the rules shouldn't trip on them.
    static func withoutMarks(_ text: String) -> String {
        text.replacingOccurrences(of: "(?<=[\\p{L}\\p{N}])_+(?=[\\p{L}\\p{N}])", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "_", with: "")
    }

    /// Lower-cases, strips accents, joins words split across lines, and unifies Arabic and Urdu letters.
    static func normalize(_ text: String) -> String {
        var s = withoutMarks(text).replacingOccurrences(of: "-\\s*\\n\\s*", with: "", options: .regularExpression)
        s = s.lowercased()
        for (from, to) in [("ı", "i"), ("’", "'"), ("‘", "'"), ("œ", "oe"), ("ß", "ss"),
                           ("ـ", ""), ("ی", "ي"), ("ى", "ي"), ("ک", "ك"), ("ہ", "ه"), ("ھ", "ه"),
                           ("ة", "ه"), ("ۃ", "ه"), ("أ", "ا"), ("إ", "ا"), ("آ", "ا"), ("ے", "ي")] {
            s = s.replacingOccurrences(of: from, with: to)
        }
        // Decompose, then drop combining marks (accents, Arabic vowel signs).
        let kept = s.decomposedStringWithCanonicalMapping.unicodeScalars.filter {
            !CharacterSet.nonBaseCharacters.contains($0)
        }
        s = String(String.UnicodeScalarView(kept))
        return s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    }

    /// Builds a whole-word pattern. `*` in a term matches any letters, for German-style compounds.
    static func pattern(for terms: [String]) -> NSRegularExpression {
        let parts = terms.map(normalize).sorted { $0.count > $1.count }.map { term -> String in
            let escaped = NSRegularExpression.escapedPattern(for: term)
                .replacingOccurrences(of: "\\*", with: "\\p{L}*")
                .replacingOccurrences(of: " ", with: "[\\s-]+")
            let isArabic = term.unicodeScalars.contains { (0x600...0x6FF).contains($0.value) }
            // Arabic joins "and", "with" and "the" to the following word.
            return isArabic ? "(?:و|ب|ل)?(?:ال)?" + escaped : escaped
        }
        let source = "(?<![\\p{L}\\p{N}])(?:" + parts.joined(separator: "|") + ")(?![\\p{L}\\p{N}])"
        // The terms are fixed in the app, and the tests build every pattern.
        return try! NSRegularExpression(pattern: source)
    }

    static func matches(_ regex: NSRegularExpression, in text: String) -> [NSRange] {
        regex.matches(in: text, range: NSRange(location: 0, length: (text as NSString).length)).map(\.range)
    }

    /// Blanks out phrases without changing the length of the text.
    static func mask(_ regex: NSRegularExpression, in text: String) -> String {
        let result = NSMutableString(string: text)
        for range in matches(regex, in: text) {
            result.replaceCharacters(in: range, with: String(repeating: "_", count: range.length))
        }
        return result as String
    }

    /// Parts of the text that are only "may contain" warnings.
    static func traceRanges(in text: String) -> [NSRange] {
        matches(traceRegex, in: text)
    }

    private static let traceRegex = try! NSRegularExpression(
        pattern: "(?:may (?:also )?contain|may be present|traces? of|peut contenir|traces? de|kann spuren|spuren von|puede contener|trazas de|puo contenere|tracce di|kan sporen|eser miktarda|mungkin mengandung|قد يحتوي)[^.;]{0,120}")

    /// True when the word is preceded or followed by something like "no", "without" or "-free".
    static func isNegated(_ range: NSRange, in text: String) -> Bool {
        let ns = text as NSString
        let start = max(0, range.location - 28)
        let before = ns.substring(with: NSRange(location: start, length: range.location - start))
        if before.range(of: "(?:^|[^\\p{L}])(?:no|non|not|without|free from|free of|0%|zero|sans|sans d'|pas de|ohne|sin|senza|zonder|tanpa|does not contain|contains no|contains no added|no added|خالي من|بدون|بغير)[\\s-]*$",
                        options: .regularExpression) != nil { return true }
        let end = range.location + range.length
        let after = ns.substring(with: NSRange(location: end, length: min(8, ns.length - end)))
        return after.range(of: "^(?:[\\s-]+free(?![\\p{L}])|frei(?![\\p{L}])|[\\s-]+frei(?![\\p{L}]))", options: .regularExpression) != nil
    }

    /// Decides whether text read from a pack is an ingredient list rather than a front label.
    static func looksLikeIngredients(_ raw: String) -> Bool {
        let text = normalize(raw)
        let ns = text as NSString
        if let header = matches(headerRegex, in: text).first {
            let rest = ns.substring(from: header.location + header.length)
            return rest.filter(\.isLetter).count >= 4
        }
        let parts = text.split(whereSeparator: { ",،;".contains($0) }).filter { $0.contains(where: \.isLetter) }
        return parts.count >= 4
    }

    private static let headerRegex = pattern(for: [
        "ingredients", "ingredient", "ingrédients", "zutaten", "ingredientes", "ingredienti",
        "ingrediënten", "içindekiler", "komposisi", "bahan-bahan", "ramuan", "مكونات", "المكونات",
        "اجزاء", "اجزائے ترکیبی"])
}

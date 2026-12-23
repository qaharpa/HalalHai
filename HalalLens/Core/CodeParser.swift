import Foundation

/// Works out what a scanned barcode or QR code holds.
enum CodeParser {
    enum Result: Equatable {
        /// A product number to look up.
        case product(String)
        /// A web page, usually the maker's site.
        case website(URL)
        case unusable
    }

    static func parse(_ payload: String) -> Result {
        let text = payload.trimmingCharacters(in: .whitespacesAndNewlines)
        if isProductNumber(text) { return .product(text) }
        if let long = expandUPCE(text) { return .product(long) }

        // GS1 codes: https://example.com/01/09506000134352, or (01)09506000134352 and 0109506000134352...
        for pattern in ["/01/(\\d{8,14})(?:[/?#]|$)", "^\\(01\\)(\\d{14})", "^\\u001d?01(\\d{14})"] {
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
               let range = Range(match.range(at: 1), in: text) {
                var gtin = String(text[range])
                guard isProductNumber(gtin) else { continue }
                if gtin.count == 14, gtin.hasPrefix("0") { gtin.removeFirst() }
                return .product(gtin)
            }
        }
        if let url = URL(string: text), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme), url.host != nil {
            return .website(url)
        }
        return .unusable
    }

    /// Small American packs use a shortened 8-digit code. This restores the full 12 digits.
    static func expandUPCE(_ text: String) -> String? {
        let d = text.map(String.init)
        guard d.count == 8, text.allSatisfy({ $0.isASCII && $0.isNumber }), d[0] == "0" || d[0] == "1" else { return nil }
        let middle: String
        switch d[6] {
        case "0", "1", "2": middle = d[1] + d[2] + d[6] + "0000" + d[3] + d[4] + d[5]
        case "3":           middle = d[1] + d[2] + d[3] + "00000" + d[4] + d[5]
        case "4":           middle = d[1] + d[2] + d[3] + d[4] + "00000" + d[5]
        default:            middle = d[1] + d[2] + d[3] + d[4] + d[5] + "0000" + d[6]
        }
        let full = d[0] + middle + d[7]
        return isProductNumber(full) ? full : nil
    }

    /// Right length and a correct check digit.
    static func isProductNumber(_ text: String) -> Bool {
        guard [8, 12, 13, 14].contains(text.count), text.allSatisfy({ $0.isASCII && $0.isNumber }) else { return false }
        let digits = text.compactMap(\.wholeNumberValue)
        let sum = digits.dropLast().reversed().enumerated().reduce(0) { $0 + $1.element * ($1.offset % 2 == 0 ? 3 : 1) }
        return (10 - sum % 10) % 10 == digits.last
    }
}

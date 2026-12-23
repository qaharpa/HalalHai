// Turns the iPhone app's rules into web/src/rules.json, so both apps share one rule book.
// Run it through export-rules.sh.
import Foundation

func json(_ value: Any) -> Data {
    try! JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
}
let levels: [Finding.Level: String] = [.note: "note", .doubtful: "doubtful", .haram: "haram"]
let args = CommandLine.arguments

let rules: [[String: Any]] = IngredientRules.all.map { r in
    var row: [String: Any] = ["level": levels[r.level]!, "reasonKey": r.reasonKey, "terms": r.terms.pattern]
    if let e = r.exceptions { row["exceptions"] = e.pattern }
    return row
}
var additives: [String: [String]] = [:]
for (n, v) in IngredientRules.additives { additives[String(n)] = [levels[v.0]!, v.1] }
var diet: [String: Any] = [:]
for need in DietNeed.allCases {
    var row: [String: Any] = ["tags": (DietChecker.tags[need] ?? []).sorted()]
    if let r = DietChecker.rules[need] {
        row["terms"] = r.terms.pattern
        if let e = r.except { row["exceptions"] = e.pattern }
    }
    diet[need.rawValue] = row
}
let patterns: [String: String] = [
    "trace": TextTools.traceRegex.pattern, "header": TextTools.headerRegex.pattern,
    "coded": HalalAnalyzer.coded.pattern, "classGroup": HalalAnalyzer.classGroup.pattern, "bare": HalalAnalyzer.bare.pattern,
    "claim": HalalAnalyzer.claim.pattern, "denial": HalalAnalyzer.denial.pattern, "partial": HalalAnalyzer.partial.pattern,
]
try! json(["rules": rules, "additives": additives, "haramCategories": IngredientRules.haramCategories, "diet": diet,
           "needs": DietNeed.allCases.map(\.rawValue), "patterns": patterns]).write(to: URL(fileURLWithPath: args[1]))

// Optional: the iPhone app's answers for a list of inputs, for the web tests to compare with.
if args.count > 3 {
    let inputs = try! JSONDecoder().decode([CheckInput].self, from: Data(contentsOf: URL(fileURLWithPath: args[2])))
    let encoder = JSONEncoder()
    let out: [[String: Any]] = inputs.map { input in
        let v = HalalAnalyzer.analyze(input)
        return ["input": try! JSONSerialization.jsonObject(with: encoder.encode(input)),
                "status": v.status.rawValue, "summaryKey": v.summaryKey,
                "findings": v.findings.map { [levels[$0.level]!, $0.term, $0.reasonKey] },
                "alerts": DietChecker.alerts(for: input, needs: Set(DietNeed.allCases)).map { [$0.need.rawValue, $0.term, $0.isTrace ? "trace" : "contains"] },
                "isList": TextTools.looksLikeIngredients(input.ingredients ?? "")]
    }
    try! JSONSerialization.data(withJSONObject: out, options: [.sortedKeys, .withoutEscapingSlashes]).write(to: URL(fileURLWithPath: args[3]))
}

// Tests for the halal-checking rules. Run from the project folder on a Mac:
//   swiftc HalalLens/Core/*.swift CoreTests/main.swift -o /tmp/coretests && /tmp/coretests
import Foundation

var passed = 0, failed = 0
func check(_ ok: Bool, _ name: String, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { failed += 1; print("FAIL:", name, detail()) }
}
func label(_ text: String, _ edit: (inout CheckInput) -> Void = { _ in }) -> Verdict {
    var i = CheckInput(source: .label); i.ingredients = text; edit(&i); return HalalAnalyzer.analyze(i)
}
func expect(_ text: String, _ status: HalalStatus, _ reason: String? = nil) {
    let v = label(text)
    let ok = v.status == status && (reason == nil || v.findings.contains { $0.reasonKey == "reason." + reason! })
    check(ok, text, "got \(v.status) \(v.findings.map { $0.term + "/" + $0.reasonKey })")
}

// Clear haram
expect("Ingredients: water, pork (20%), salt", .haram, "pork")
expect("Sugar, glucose syrup, pork gelatine", .haram, "pork")
expect("Tomato, white wine, salt", .haram, "alcohol")
expect("Zutaten: Schweinefleisch, Salz", .haram, "pork")
expect("Ingrédients : jambon, sel, vin blanc", .haram, "pork")
expect("المكونات: لحم الخنزير، ملح", .haram, "pork")
expect("اجزاء: خنزیر، نمک", .haram, "pork")
expect("İçindekiler: domuz yağı, tuz", .haram, "pork")
expect("Komposisi: daging babi, garam", .haram, "pork")
expect("Sugar, ethyl alcohol, flavour", .haram, "alcohol")
expect("Carrier (E1510), sugar", .haram, "alcohol")
// Meats that were missed before
expect("Kangaroo, salt", .doubtful, "meat")
expect("Wallaby, salt", .doubtful, "meat")
expect("Rabbit, salt", .doubtful, "meat")
expect("Hare, salt", .doubtful, "meat")
expect("Deer, salt", .doubtful, "meat")
expect("Emu, salt", .doubtful, "meat")
expect("Ostrich, salt", .doubtful, "meat")
expect("Camel, salt", .doubtful, "meat")
expect("Buffalo, salt", .doubtful, "meat")
expect("Bison, salt", .doubtful, "meat")
expect("Quail, salt", .doubtful, "meat")
expect("Pheasant, salt", .doubtful, "meat")
expect("Pigeon, salt", .doubtful, "meat")
expect("Liver, salt", .doubtful, "meat")
expect("Kidney, salt", .doubtful, "meat")
expect("Offal, salt", .doubtful, "meat")
expect("Tripe, salt", .doubtful, "meat")
expect("Broth, salt", .doubtful, "meat")
expect("Bresaola, salt", .doubtful, "meat")
expect("Pastrami, salt", .doubtful, "meat")
expect("Jerky, salt", .doubtful, "meat")
expect("Minced liver (lamb), onion", .doubtful, "meat")
expect("Lapin, sel", .doubtful, "meat")
expect("Leberwurst, Salz", .doubtful, "meat")
expect("Boar, salt", .haram, "pork")
expect("Wild boar, salt", .haram, "pork")
expect("Wildschwein, Salz", .haram, "pork")
expect("Horse, salt", .haram, "forbiddenAnimal")
expect("Halal kangaroo, salt", .halal)
expect("Kidney beans, salt", .halal)
expect("Buffalo milk, salt", .halal)
expect("Buffalo mozzarella, salt", .halal)
expect("Quail eggs, salt", .halal)
expect("Pigeon peas, salt", .halal)
expect("Vegetable broth, salt", .halal)
expect("Camel milk, salt", .halal)
expect("Horseradish, salt", .halal)
expect("Horse mackerel, salt", .halal)
expect("Cod liver oil, salt", .halal)
expect("Kangaroo Island honey, salt", .halal)
expect("Mushroom jerky, salt", .halal)
expect("sugar, BA-\nCON, salt", .haram, "pork")
// Doubtful
expect("Sugar, gelatine, colour (E120)", .doubtful, "carmine")
expect("Flour, emulsifier (471), salt", .doubtful, "emulsifier")
expect("Flour, emulsifiers (322, 471), salt", .doubtful, "emulsifier")
expect("Flour, emulsifiers (soy lecithin, 471), salt", .doubtful, "emulsifier")
expect("Flour, emulsifier: E 472e, salt", .doubtful, "emulsifier")
expect("Flour, flavour enhancers (627, 631)", .doubtful, "nucleotide")
expect("Emulsifier INS 471, sugar", .doubtful, "emulsifier")
expect("Mono- and diglycerides of fatty acids, sugar", .doubtful, "emulsifier")
expect("Chicken, salt, water", .doubtful, "meat")
expect("Turkey bacon, salt", .doubtful, "meat")
expect("Rindergelatine, Zucker", .doubtful, "gelatine")
expect("Glucose, Speisegelatine", .doubtful, "gelatine")
expect("Wheat, sugar. May contain traces of pork.", .doubtful, "traces")
expect("مكونات: سكر، جيلاتين", .doubtful, "gelatine")
expect("اجزاء: چینی، جیلاٹن", .doubtful, "gelatine")
expect("سكر، والجيلاتين، ماء", .doubtful, "gelatine")
expect("Halal beef, emulsifier (471)", .doubtful, "emulsifier")
expect("Sugar, gelatine (halal), E471", .doubtful, "emulsifier")
expect("Milk, rennet, salt", .doubtful, "rennet")
expect("Potato, bacon flavour, salt", .doubtful, "meat")
// Clean, including words that only look haram
expect("Water, sugar, salt, citric acid (330)", .halal)
expect("Tomato, wine vinegar, apple cider vinegar", .halal)
expect("Sugar alcohols (sorbitol), cocoa mass", .halal)
expect("Hamburger bun: wheat flour, yeast", .halal)
expect("Pork free. Rice, salt", .halal)
expect("Rice, salt, contains no alcohol", .halal)
expect("Sugar, fish gelatine", .halal)
expect("Vegetable glycerine, water", .halal)
expect("Ginger, sugar, graham flour, original spice", .halal)
expect("Coconut milk, lemon rind", .halal)
expect("Blood orange juice, water", .halal)
expect("Milk, vegetarian rennet, salt", .halal)
expect("Rice (471 g), salt", .halal)
expect("Halal beef, salt, pepper", .halal)
expect("Alcohol-free vanilla flavour, sugar", .halal)
expect("Tomatoes, dried figs. Product of Turkey.", .halal)
expect("Ham madde: buğday unu, su", .halal)
expect("Milk, whey powder, salt", .halal, "dairy")
// Trickier wording
expect("Sugar, alcohol-free flavour, lard", .haram, "pork")
expect("Beef (halal certified), wine", .haram, "alcohol")
expect("Gluten-free flour, pork", .haram, "pork")
expect("Milk, sugar, sans alcool", .halal)
expect("Contains 0.5% alcohol, sugar", .haram, "alcohol")
expect("Energy 471 kJ, water, salt", .halal)
expect("Pork-free gelatine, sugar", .doubtful, "gelatine")
expect("Rice, sugar, vanilla extract", .doubtful, "vanilla")
expect("COLOURS (102, 120, 133), sugar", .doubtful, "carmine")
expect("سكر، بدون كحول، ماء", .halal)
// Certification
check(label("Chicken, salt, E471\nHALAL CERTIFIED").status == .halal, "logo line")
check(label("Pork, salt\nHALAL").summaryKey == "summary.conflict", "conflict")
check(label("Chicken, salt\nNOT HALAL").status == .haram, "not halal")
check(label("Chicken, salt") { $0.certifiedHalal = true }.status == .halal, "db certified")
check(label("Chicken, salt") { $0.productName = "Halal Chicken Nuggets" }.status == .halal, "halal in name")
// Never "halal" without evidence
check(HalalAnalyzer.analyze(CheckInput(source: .barcode)).status == .unknown, "no info")
check(label("water, salt") { $0.readable = false }.status == .unknown, "blurry")
check(label("woda, sól") { $0.languageSupported = false }.status == .unknown, "language")
check(label("pork, salt") { $0.readable = false }.status == .haram, "blurry pork still haram")
var g = CheckInput(source: .photo); g.visualGuess = VisualGuess(label: "beer", kind: .alcohol)
check(HalalAnalyzer.analyze(g).status == .doubtful, "beer look")
g.visualGuess = VisualGuess(label: "pizza", kind: .otherFood); check(HalalAnalyzer.analyze(g).status == .unknown, "pizza look")
var b = CheckInput(source: .barcode); b.categories = ["en:beverages", "en:wines"]
check(HalalAnalyzer.analyze(b).status == .haram, "wine category")
b.categories = ["en:non-alcoholic-beverages"]; check(HalalAnalyzer.analyze(b).status == .unknown, "soft drink")
b.additives = ["en:e471"]; check(HalalAnalyzer.analyze(b).status == .doubtful, "additive tag")
// Diet alerts
func diet(_ t: String, _ n: Set<DietNeed>, _ e: (inout CheckInput) -> Void = { _ in }) -> [DietAlert] {
    var i = CheckInput(source: .label); i.ingredients = t; e(&i); return DietChecker.alerts(for: i, needs: n)
}
check(diet("Coconut milk, cocoa butter", [.milk]).isEmpty, "coconut milk")
check(diet("Whey, sugar", [.milk, .nuts]).map(\.need) == [.milk], "whey")
check(diet("Sugar. May contain traces of peanuts.", [.peanuts]).first?.isTrace == true, "trace peanuts")
check(diet("Peanuts. May contain peanuts.", [.peanuts]).first?.isTrace == false, "real beats trace")
check(diet("sugar", [.eggs]) { $0.traces = ["en:eggs"] }.first?.isTrace == true, "trace tag")
check(diet("sugar", [.nuts]) { $0.allergens = ["en:nuts"] }.count == 1, "allergen tag")
check(diet("Gelatine, sugar", [.vegetarian]).count == 1, "veg gelatine")
check(diet("Honey, oats", [.vegan, .vegetarian]).map(\.need) == [.vegan], "honey")
check(diet("Rice. May contain fish.", [.vegetarian]).isEmpty, "veg trace")
check(diet("preservative (220), 220 ml", [.sulphites]).count == 1, "sulphite")
check(diet("eggplant, salt", [.eggs]).isEmpty, "eggplant")
check(diet("ثوم، حليب", [.milk]).count == 1, "arabic milk")
check(diet("نمک، سیلری", [.celery]).count == 1, "urdu celery")
// Codes
check(CodeParser.parse("9300675024235") == .product("9300675024235"), "ean13")
check(CodeParser.parse("9300675024236") != .product("9300675024236"), "bad check digit")
check(CodeParser.parse("https://id.gs1.org/01/09506000134352?17=250101") == .product("9506000134352"), "gs1 link")
check(CodeParser.parse("(01)09506000134352") == .product("9506000134352"), "gs1 ai")
check(CodeParser.parse("https://example.com/x") == .website(URL(string: "https://example.com/x")!), "url")
check(CodeParser.parse("04252614") == .product("042100005264"), "upc-e")
check(CodeParser.parse("hello") == .unusable, "text")
// Is it an ingredient list?
check(TextTools.looksLikeIngredients("INGREDIENTS: Sugar, salt"), "header")
check(!TextTools.looksLikeIngredients("SMOKED HAM 200g"), "front of pack")
check(TextTools.looksLikeIngredients("sugar, salt, water, flour"), "list")
check(!TextTools.looksLikeIngredients("Ingredients:"), "header only")
check(TextTools.looksLikeIngredients("المكونات: سكر، ملح"), "arabic header")

// Open Food Facts puts underscores around allergens
check(TextTools.withoutMarks("Nuts (_Peanuts_ 22%), _Soy_ Protein, _milk_powder") == "Nuts (Peanuts 22%), Soy Protein, milk powder", "marks removed")
for text in ["sugar, _fish_ gelatine", "sugar, _pork_ gelatine", "free from _pork_, sugar", "_milk_, _wine_ vinegar", "_wheat_ flour, _beer_"] {
    check(label(text) == label(text.replacingOccurrences(of: "_", with: "")), "marks make no difference", text)
}

// The game: every food has the same answer as on the website, and every reason has a text
struct Exported: Decodable { var answer: String }
let gameData = try! Data(contentsOf: URL(fileURLWithPath: "HalalLens/Resources/Game.json"))
let foods = try! Game.foods(from: gameData), exported = try! JSONDecoder().decode([Exported].self, from: gameData)
for (food, web) in zip(foods, exported) {
    let name = "game " + (food.name["en"] ?? "?")
    check(food.answer.rawValue == web.answer, name, food.answer.rawValue)
    check(food.answer == .halal || !food.reasons.isEmpty, name + " reason")
    for row in [food.name] + food.ingredients { for l in ["en", "ar", "ur", "fr"] { check(!(row[l] ?? "").isEmpty, name + " " + l) } }
}
let firstRound = Game.newRound(from: foods, last: []), secondRound = Game.newRound(from: foods, last: firstRound)
check(firstRound.count == Game.roundLength && secondRound.count == Game.roundLength, "game round length")
check(!secondRound.contains(where: firstRound.contains), "game round repeats")

// Cosmetics: the same answers as on the website
struct BeautyCase: Decodable { var ingredients: String; var name: String?; var looks: Bool; var status: String; var summaryKey: String; var findings: [String] }
let beautyCases = try! JSONDecoder().decode([BeautyCase].self, from: Data(contentsOf: URL(fileURLWithPath: "CoreTests/beauty-answers.json")))
for item in beautyCases {
    var input = CheckInput(source: .label)
    input.ingredients = item.ingredients; input.productName = item.name; input.kind = .beauty
    let verdict = input.verdict, name = "beauty " + item.ingredients
    check(BeautyChecker.looksLikeBeauty(item.ingredients) == item.looks, name, "looks like cosmetics")
    check(verdict.status.rawValue == item.status, name, verdict.status.rawValue)
    check(verdict.summaryKey == item.summaryKey, name, verdict.summaryKey)
    let found = verdict.findings.map { "\($0.level)|\($0.term)|\($0.reasonKey)" }
    check(found == item.findings, name, found.joined(separator: "; "))
}
// Scans saved before cosmetics could be checked still open
check((try? JSONDecoder().decode(CheckInput.self, from: JSONEncoder().encode(CheckInput(source: .typed))))?.isBeauty == false, "old scans are food")

// Every text key exists in every language
let path = CommandLine.arguments.dropFirst().first ?? "HalalLens/Resources/Strings.json"
let table = try! JSONDecoder().decode([String: [String: String]].self, from: Data(contentsOf: URL(fileURLWithPath: path)))
for (key, row) in table { for l in ["en", "ar", "ur", "fr"] { check(!(row[l] ?? "").isEmpty, "string \(key) \(l)") } }
for f in foods { for r in f.reasons { check(table[r.reasonKey] != nil, r.reasonKey) } }
for r in IngredientRules.all { check(table[r.reasonKey] != nil, r.reasonKey) }
for r in BeautyRules.all { check(table[r.reasonKey] != nil, r.reasonKey) }
for (_, r) in IngredientRules.additives.values { check(table[r] != nil, r) }
for n in DietNeed.allCases { check(table["need." + n.rawValue] != nil, n.rawValue) }
for s in HalalStatus.allCases { check(table["status." + s.rawValue] != nil, s.rawValue) }
print("\(passed) passed, \(failed) failed")
exit(failed == 0 ? 0 : 1)

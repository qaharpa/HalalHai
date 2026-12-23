import Foundation

/// Things a person can ask to be warned about.
enum DietNeed: String, Codable, CaseIterable, Identifiable {
    case gluten, milk, eggs, peanuts, nuts, sesame, soy, fish, shellfish, mustard, celery, lupin, sulphites
    case vegetarian, vegan
    var id: String { rawValue }
    static let allergens: [DietNeed] = allCases.filter { $0 != .vegetarian && $0 != .vegan }
}

struct DietAlert: Equatable, Identifiable {
    var need: DietNeed
    var term: String
    /// Only a "may contain" warning.
    var isTrace: Bool
    var id: String { need.rawValue }
}

enum DietChecker {
    /// Reports what was found. An empty result means "nothing found", never "safe".
    static func alerts(for input: CheckInput, needs: Set<DietNeed>) -> [DietAlert] {
        let text = TextTools.normalize([input.ingredients, input.productName, input.packText].compactMap { $0 }.joined(separator: " . "))
        let traces = TextTools.traceRanges(in: text)
        let halalFindings = HalalAnalyzer.scan(text)

        return DietNeed.allCases.filter(needs.contains).compactMap { need in
            if let tag = tags[need], !Set(input.allergens).isDisjoint(with: tag) {
                return DietAlert(need: need, term: "", isTrace: false)
            }
            var traceTerm: String?
            if let rule = rules[need] {
                let searchable = rule.except.map { TextTools.mask($0, in: text) } ?? text
                for range in TextTools.matches(rule.terms, in: searchable) where !TextTools.isNegated(range, in: text) {
                    let term = (text as NSString).substring(with: range)
                    if traces.contains(where: { NSIntersectionRange($0, range).length > 0 }) { traceTerm = traceTerm ?? term }
                    else { return DietAlert(need: need, term: term, isTrace: false) }
                }
            }
            if need == .vegetarian || need == .vegan {
                let animal: Set<String> = ["reason.pork", "reason.meat", "reason.gelatine", "reason.animalFat", "reason.blood",
                                           "reason.carmine", "reason.forbiddenAnimal", "reason.bone"]
                if let f = halalFindings.first(where: { animal.contains($0.reasonKey) }) {
                    return DietAlert(need: need, term: f.term, isTrace: false)
                }
                return nil // "May contain" warnings are about allergies, not diet.
            }
            if let tag = tags[need], !Set(input.traces).isDisjoint(with: tag) {
                return DietAlert(need: need, term: "", isTrace: true)
            }
            return traceTerm.map { DietAlert(need: need, term: $0, isTrace: true) }
        }
    }

    private static let tags: [DietNeed: Set<String>] = [
        .gluten: ["en:gluten"], .milk: ["en:milk"], .eggs: ["en:eggs"], .peanuts: ["en:peanuts"], .nuts: ["en:nuts"],
        .sesame: ["en:sesame-seeds"], .soy: ["en:soybeans"], .fish: ["en:fish"], .shellfish: ["en:crustaceans", "en:molluscs"],
        .mustard: ["en:mustard"], .celery: ["en:celery"], .lupin: ["en:lupin"], .sulphites: ["en:sulphur-dioxide-and-sulphites"],
        .vegan: ["en:milk", "en:eggs", "en:fish", "en:crustaceans", "en:molluscs"], .vegetarian: ["en:fish", "en:crustaceans", "en:molluscs"],
    ]

    private struct Rule {
        let terms: NSRegularExpression, except: NSRegularExpression?
        init(_ terms: [String], except: [String] = []) {
            self.terms = TextTools.pattern(for: terms)
            self.except = except.isEmpty ? nil : TextTools.pattern(for: except)
        }
    }

    private static let milk = ["milk", "butter", "cream", "cheese", "whey", "casein", "caseinate", "lactose", "yoghurt", "yogurt", "ghee", "buttermilk", "milk solids",
                               "lait", "beurre", "crème", "fromage", "lactosérum", "*milch*", "sahne", "käse*", "molke*", "leche", "mantequilla", "nata", "queso", "latte", "burro", "panna", "formaggio",
                               "melk*", "süt", "süt tozu", "susu", "keju", "حليب", "لبن", "زبدة", "جبن", "دودھ", "مکھن"]
    private static let milkExcept = ["coconut milk", "coconut cream", "almond milk", "oat milk", "soy milk", "rice milk", "cocoa butter", "peanut butter", "almond butter",
                                     "shea butter", "nut butter", "butter beans", "cream of tartar", "beurre de cacao", "lait de coco", "crème de coco", "crème de tartre", "vegan cheese", "burro di cacao", "manteca de cacao",
                                     "leche de coco", "latte di cocco", "حليب جوز الهند", "زبدة الكاكاو"]
    private static let eggs = ["egg", "eggs", "egg white", "egg yolk", "albumen", "albumin", "mayonnaise", "oeuf", "oeufs", "ei", "eier", "eigelb", "*vollei*", "huevo", "huevos", "uovo", "uova", "eieren", "yumurta", "telur", "بيض", "انڈا", "انڈے"]
    private static let fish = ["fish", "anchovy", "anchovies", "salmon", "tuna", "cod", "sardine", "sardines", "poisson", "thon", "saumon", "fisch*", "pescado", "atún", "pesce", "tonno", "vis", "balık", "ikan", "سمك", "تونة", "مچھلی"]
    private static let shellfish = ["prawn", "prawns", "shrimp", "shrimps", "crab", "lobster", "crayfish", "crustacean", "crustaceans", "shellfish", "mollusc", "molluscs", "oyster", "oysters",
                                    "mussel", "mussels", "squid", "octopus", "clam", "clams", "scallop", "scallops", "crevette", "crevettes", "crabe", "garnelen", "krebstiere", "gambas", "camarón", "gamberi", "garnalen", "karides", "udang", "روبيان", "جمبري", "جھینگا"]

    private static let rules: [DietNeed: Rule] = [
        .gluten: Rule(["wheat", "gluten", "barley", "rye", "spelt", "semolina", "durum", "malt", "oats", "oat", "couscous", "bulgur", "blé", "orge", "seigle", "froment", "weizen*", "gerste*", "roggen*", "dinkel*", "hafer*", "trigo", "cebada",
                       "frumento", "grano", "orzo", "tarwe*", "buğday", "arpa", "gandum", "terigu", "قمح", "شعير", "غلوتين", "جلوتين", "گندم", "جو"], except: ["blé noir", "wheat free"]),
        .milk: Rule(milk, except: milkExcept),
        .eggs: Rule(eggs, except: ["egg free"]),
        .peanuts: Rule(["peanut", "peanuts", "groundnut", "groundnuts", "peanut butter", "arachide", "arachides", "cacahuète", "cacahuètes", "erdnuss*", "erdnüsse", "cacahuete", "cacahuetes", "arachidi", "pinda*", "yer fıstığı", "kacang tanah", "فول سوداني", "الفول السوداني", "مونگ پھلی"]),
        .nuts: Rule(["nuts", "tree nuts", "almond", "almonds", "hazelnut", "hazelnuts", "walnut", "walnuts", "cashew", "cashews", "pistachio", "pistachios", "pecan", "pecans", "macadamia", "macadamias", "brazil nut", "brazil nuts",
                     "amande", "amandes", "noisette", "noisettes", "noix", "mandel*", "haselnuss*", "haselnüsse", "walnuss*", "nüsse", "almendra", "almendras", "avellana", "avellanas", "nueces", "mandorle", "nocciole", "noci", "noten", "amandelen",
                     "fındık", "badem", "ceviz", "kacang almond", "مكسرات", "لوز", "بندق", "جوز", "فستق", "كاجو", "بادام", "اخروٹ", "کاجو", "پستہ"], except: ["noix de coco", "noix de muscade", "جوز الهند", "جوزة الطيب", "ground nuts"]),
        .sesame: Rule(["sesame", "tahini", "sésame", "sesam*", "sésamo", "sesamo", "susam", "tahin", "wijen", "سمسم", "طحينة", "تل"]),
        .soy: Rule(["soy", "soya", "soybean", "soybeans", "soya bean", "soya beans", "tofu", "edamame", "soja*", "kedelai", "صويا", "سویا"]),
        .fish: Rule(fish), .shellfish: Rule(shellfish, except: ["oyster mushroom", "oyster mushrooms"]),
        .mustard: Rule(["mustard", "moutarde", "senf*", "mostaza", "senape", "mosterd*", "hardal", "خردل", "سرسوں"]),
        .celery: Rule(["celery", "celeriac", "céleri", "sellerie*", "apio", "sedano", "selderij", "kereviz", "seledri", "كرفس", "سیلری"]),
        .lupin: Rule(["lupin", "lupine", "lupins", "lupinen*", "altramuz", "altramuces", "lupini", "ترمس"]),
        .sulphites: Rule(["sulphite", "sulphites", "sulfite", "sulfites", "sulphur dioxide", "sulfur dioxide", "metabisulphite", "metabisulfite", "sulfit*", "schwefeldioxid", "sulfitos", "solfiti",
                          "e220", "e221", "e222", "e223", "e224", "e225", "e226", "e227", "e228", "220", "221", "222", "223", "224", "228", "كبريتيت"], except: ["220 g", "220 mg", "220 ml", "220 kj", "220 kcal", "221 kcal", "222 kcal", "223 kcal", "224 kcal", "228 kcal"]),
        .vegetarian: Rule(fish + shellfish + ["animal rennet"], except: ["oyster mushroom", "oyster mushrooms"]),
        .vegan: Rule(fish + shellfish + milk + eggs + ["honey", "miel", "honig", "miele", "beeswax", "bal", "madu", "عسل", "شہد", "shellac", "e901", "e904", "animal rennet"], except: milkExcept + ["oyster mushroom", "oyster mushrooms"]),
    ]
}

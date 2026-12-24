import Foundation

/// The rule book. Have it reviewed by a halal authority before release, and extend it here.
struct IngredientRule {
    let level: Finding.Level
    let reasonKey: String
    let terms: NSRegularExpression
    /// Harmless phrases that contain a flagged word, such as "wine vinegar".
    let exceptions: NSRegularExpression?

    init(_ level: Finding.Level, _ reason: String, _ terms: [String], except: [String] = []) {
        self.level = level
        self.reasonKey = "reason." + reason
        self.terms = TextTools.pattern(for: terms)
        self.exceptions = except.isEmpty ? nil : TextTools.pattern(for: except)
    }
}

enum IngredientRules {
    static let all: [IngredientRule] = [
        IngredientRule(.haram, "pork", [
            "pork", "porks", "pig", "pigs", "swine", "ham", "hams", "bacon", "lard", "lardons", "gammon", "porcine",
            "prosciutto", "pancetta", "guanciale", "pepperoni", "mortadella", "speck", "pork gelatine", "pork gelatin",
            "porc", "porcs", "jambon", "saindoux", "cochon", "schwein*", "schinken*", "schmalz", "cerdo", "jamón", "tocino",
            "maiale", "suino", "strutto", "lardo", "varken*", "spek", "domuz", "babi",
            "boar", "boars", "sanglier", "wildschwein*", "jabalí", "cinghiale",
            "خنزير", "خنزیر", "سور کا گوشت", "بيكون"
        ], except: [
            "turkey bacon", "beef bacon", "lamb bacon", "chicken bacon", "vegan bacon", "veggie bacon", "vegetarian bacon",
            "turkey ham", "chicken ham", "beef ham", "vegan ham", "beef pepperoni", "turkey pepperoni", "vegan pepperoni",
            "beef mortadella", "chicken mortadella", "turkey mortadella", "bacon flavour", "bacon flavor", "bacon flavouring",
            "bacon flavoring", "ham flavour", "ham flavor", "ham madde", "ham şeker", "jambon de dinde", "jambon de poulet",
            "guinea pig", "boar's head", "boars head"
        ]),
        IngredientRule(.haram, "alcohol", [
            "alcohol", "ethanol", "ethyl alcohol", "wine", "wines", "beer", "beers", "rum", "brandy", "whisky", "whiskey", "bourbon",
            "liqueur", "liqueurs", "liquor", "cider", "sherry", "champagne", "prosecco", "cognac", "vodka", "gin", "tequila", "kirsch", "marsala",
            "amaretto", "mirin", "sake", "lager", "alcool", "vin", "vin blanc", "vin rouge", "bière", "alkohol", "wein", "weisswein",
            "rotwein", "bier", "alcohol etílico", "vino", "cerveza", "birra", "wijn", "alkol", "şarap", "bira", "arak",
            "كحول", "خمر", "نبيذ", "بيرة", "شراب مسكر", "الکحل", "الكحل"
        ], except: [
            "wine vinegar", "white wine vinegar", "red wine vinegar", "rice wine vinegar", "cider vinegar", "apple cider vinegar",
            "sherry vinegar", "champagne vinegar", "vinaigre de vin", "vinaigre de cidre", "vinaigre d'alcool", "vinagre de vino",
            "vinagre de alcohol", "aceto di vino", "aceto di vino rosso", "aceto di vino bianco", "aceto di alcool", "wijnazijn", "spirit vinegar",
            "sugar alcohol", "sugar alcohols", "cetyl alcohol", "cetearyl alcohol", "stearyl alcohol", "benzyl alcohol",
            "root beer", "ginger beer", "wine gums", "wine gum", "non alcoholic beer", "alcohol free beer", "non alcoholic wine",
            "alcohol free wine", "levure de bière", "beer yeast", "خل الكحول", "خل النبيذ"
        ]),
        IngredientRule(.haram, "blood", ["blood", "blood plasma", "blood sausage", "black pudding", "boudin noir", "blutwurst", "morcilla", "sanguinaccio", "دم"],
                       except: ["blood orange", "blood oranges", "blood sugar", "blood glucose", "blood pressure", "blood cholesterol"]),
        IngredientRule(.haram, "forbiddenAnimal", ["horse meat", "horsemeat", "horse", "viande de cheval", "pferdefleisch*", "carne de caballo", "carne di cavallo", "donkey", "frog", "frog legs", "snail", "snails", "escargot", "escargots", "alligator", "crocodile", "snake"],
                       except: ["horse mackerel", "horse chestnut", "horse gram", "horse bean", "horse beans", "horse radish"]),

        IngredientRule(.doubtful, "gelatine", [
            "gelatine", "gelatin", "gélatine", "*gelatine", "gelatina", "jelatin", "gelatines", "collagen", "hydrolysed collagen", "collagène", "kollagen", "جيلاتين", "جلاتين", "جیلیٹن", "جیلاٹن"
        ], except: ["fish gelatine", "fish gelatin", "gélatine de poisson", "fischgelatine", "vegetable gelatine", "vegetable gelatin", "vegan gelatine", "vegan gelatin", "marine collagen", "fish collagen", "sığır jelatini helal"]),
        IngredientRule(.doubtful, "meat", [
            "beef", "veal", "lamb", "mutton", "chicken", "turkey", "duck", "goose", "goat", "venison", "meat", "meats", "poultry", "sausage", "sausages",
            "salami", "chorizo", "turkey bacon", "beef bacon", "turkey ham", "chicken ham", "beef pepperoni", "turkey pepperoni",
            "bacon flavour", "bacon flavor", "bacon flavouring", "bacon flavoring", "ham flavour", "ham flavor",
            "boeuf", "veau", "agneau", "poulet", "dinde", "canard", "viande", "volaille", "saucisse", "rindfleisch*", "rinder*", "kalb*", "lamm*",
            "huhn", "hühner*", "hähnchen*", "pute*", "fleisch", "geflügel*", "ternera", "vacuno", "cordero", "pollo", "pavo", "carne",
            "manzo", "vitello", "bovino", "agnello", "tacchino", "kip", "kippen*", "rundvlees", "kalkoen", "vlees", "tavuk", "sığır eti", "dana eti",
            "hindi eti", "kuzu", "ayam", "sapi", "daging", "kambing",
            "kangaroo", "wallaby", "rabbit", "hare", "deer", "elk", "moose", "emu", "ostrich", "camel", "buffalo", "bison", "quail", "pheasant", "partridge",
            "pigeon", "squab", "guinea fowl", "liver", "livers", "kidney", "kidneys", "offal", "giblets", "gizzard", "gizzards", "tripe", "oxtail", "ox tongue",
            "brisket", "bresaola", "biltong", "pastrami", "jerky", "broth", "foie", "foie gras", "lapin", "cerf", "kaninchen*", "hirsch*", "leber*",
            "conejo", "ciervo", "hígado", "coniglio", "cervo", "fegato",
            "أرنب", "كبدة", "خرگوش", "کلیجی", "اونٹ",
            "لحم", "لحوم", "دجاج", "بقر", "بقري", "غنم", "ديك رومي", "گوشت", "مرغی", "چکن", "بیف", "مٹن"
        ], except: [
            "coconut meat", "crab meat", "lobster meat", "meat free", "plant based meat", "meat substitute", "meat alternative", "vegan sausage", "vegan sausages",
            "vegetarian sausage", "vegetarian sausages", "vegetable sausage", "goat milk", "goat's milk", "goats milk", "goat cheese", "goat's cheese",
            "duck egg", "duck eggs", "chicken egg", "chicken eggs", "hühnerei*", "lamb's lettuce", "made in turkey", "product of turkey", "produced in turkey",
            "origin turkey", "from turkey", "susu kambing",
            "kangaroo island", "white rabbit", "emu plains", "camel milk", "buffalo milk", "buffalo mozzarella", "buffalo cheese", "buffalo sauce",
            "buffalo flavour", "buffalo flavor", "quail egg", "quail eggs", "ostrich egg", "emu egg", "pigeon pea", "pigeon peas", "kidney bean", "kidney beans",
            "cod liver", "cod liver oil", "fish liver oil", "foie de morue", "liver function", "liver health", "liver disease", "kidney function",
            "kidney health", "kidney disease", "vegetable broth", "mushroom broth", "fish broth", "seafood broth", "vegan broth", "vegan jerky",
            "mushroom jerky", "soy jerky", "vegan pastrami"
        ]),
        IngredientRule(.doubtful, "animalFat", [
            "animal fat", "animal fats", "tallow", "suet", "dripping", "shortening", "animal shortening", "graisse animale", "graisse de boeuf", "suif", "tierisches fett", "talg",
            "grasa animal", "sebo", "grasso animale", "dierlijk vet", "hayvansal yağ", "lemak hewani", "lemak sapi", "دهون حيوانية", "دهن حيواني", "شحم", "حیوانی چربی", "چربی"
        ], except: ["vegetable shortening", "palm shortening", "vegetable suet"]),
        IngredientRule(.doubtful, "emulsifier", [
            "mono and diglycerides", "mono- and diglycerides", "monoglycerides", "diglycerides", "monoglyceride", "diglyceride", "mono diglycerides",
            "glyceryl monostearate", "glyceryl stearate", "stearic acid", "magnesium stearate", "calcium stearate", "sodium stearoyl lactylate", "polysorbate", "polysorbate 80", "polysorbate 60",
            "mono et diglycérides", "mono- und diglyceride", "mono und diglyceride", "mono y diglicéridos", "mono- e digliceridi", "mono e digliceridi", "monodigliserida", "mono ve digliseritler"
        ], except: ["vegetable mono and diglycerides", "vegetable monoglycerides", "vegetable magnesium stearate"]),
        IngredientRule(.doubtful, "glycerine", ["glycerine", "glycerin", "glycerol", "glycérine", "glycérol", "glicerina", "glyzerin", "gliserin", "جلسرين", "گلیسرین"],
                       except: ["vegetable glycerine", "vegetable glycerin", "vegetable glycerol", "glycérine végétale", "glicerina vegetal", "glicerina vegetale"]),
        IngredientRule(.doubtful, "carmine", ["carmine", "cochineal", "carminic acid", "carmin", "cochenille", "karmin", "cochinilla", "carminio", "karmijn", "قرمزي", "کارمائن"]),
        IngredientRule(.doubtful, "shellac", ["shellac", "confectioner's glaze", "confectioners glaze", "gomme laque", "schellack", "goma laca", "gommalacca"]),
        IngredientRule(.doubtful, "rennet", ["rennet", "animal rennet", "pepsin", "lipase", "présure", "kälberlab", "tierisches lab", "cuajo", "caglio", "stremsel", "منفحة", "انفحة"],
                       except: ["vegetable rennet", "microbial rennet", "non animal rennet", "vegetarian rennet", "présure microbienne", "microbial lipase", "caglio vegetale", "caglio microbico"]),
        IngredientRule(.doubtful, "cysteine", ["l-cysteine", "cysteine", "cystéine", "cystein", "cisteina"]),
        IngredientRule(.doubtful, "vanilla", ["vanilla extract", "extrait de vanille", "vanilleextrakt", "extracto de vainilla", "estratto di vaniglia", "خلاصة الفانيليا"]),

        IngredientRule(.note, "dairy", ["whey", "whey powder", "cheese", "cheese powder", "lactosérum", "fromage", "molke*", "käse*", "queso", "formaggio", "kaas", "peynir", "keju", "جبن", "جبنة", "پنیر"],
                       except: ["vegan cheese"]),
        IngredientRule(.note, "flavouring", ["natural flavour", "natural flavours", "natural flavor", "natural flavors", "natural flavouring", "natural flavourings", "flavouring", "flavourings", "arômes", "arôme", "aroma", "aromen", "aromas", "aromi", "perisa", "منكهات", "نكهات"]),
    ]

    /// Additive numbers whose source matters. The key is the number without its letter suffix.
    static let additives: [Int: (Finding.Level, String)] = {
        var table: [Int: (Finding.Level, String)] = [
            120: (.doubtful, "reason.carmine"), 904: (.doubtful, "reason.shellac"), 441: (.doubtful, "reason.gelatine"),
            542: (.doubtful, "reason.bone"), 920: (.doubtful, "reason.cysteine"), 921: (.doubtful, "reason.cysteine"),
            422: (.doubtful, "reason.glycerine"), 1510: (.haram, "reason.alcohol"), 1518: (.doubtful, "reason.glycerine"),
            570: (.doubtful, "reason.emulsifier"), 572: (.doubtful, "reason.emulsifier"),
            627: (.doubtful, "reason.nucleotide"), 631: (.doubtful, "reason.nucleotide"), 635: (.doubtful, "reason.nucleotide"),
            640: (.doubtful, "reason.cysteine"),
        ]
        for n in Array(430...436) + Array(470...479) + Array(481...483) + Array(491...495) {
            table[n] = (.doubtful, "reason.emulsifier")
        }
        return table
    }()

    /// Product database categories that settle the question without an ingredient list.
    static let haramCategories: [String: String] = [
        "en:alcoholic-beverages": "reason.alcohol", "en:beers": "reason.alcohol", "en:wines": "reason.alcohol", "en:spirits": "reason.alcohol", "en:hard-liquors": "reason.alcohol",
        "en:pork": "reason.pork", "en:pork-meat": "reason.pork", "en:hams": "reason.pork", "en:porks": "reason.pork", "en:pork-and-its-products": "reason.pork",
    ]
}

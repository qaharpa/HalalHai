import Foundation

// Made by web/tools/export-beauty.mjs from web/src/beauty.js. Change the rules there, not here.
enum BeautyRules {
    struct Rule {
        var level: Finding.Level
        /// A doubt that is settled when the product is vegan.
        var isAnimal: Bool
        var reasonKey: String
        var terms: NSRegularExpression
        var except: NSRegularExpression?
    }
    private static func re(_ pattern: String) -> NSRegularExpression { try! NSRegularExpression(pattern: pattern) }

    static let all: [Rule] = [
        Rule(level: .haram, isAnimal: false, reasonKey: "reason.pork",
             terms: re(##"(?<![\p{L}\p{N}])(?:adeps[\s-]+suillus|sus[\s-]+scrofa|schwein\p{L}*|porcine|suillus|swine|cerdo|suino|domuz|خنزير|pork|lard|porc|babi|pig)(?![\p{L}\p{N}])"##),
             except: nil),
        Rule(level: .doubtful, isAnimal: false, reasonKey: "beauty.alcohol",
             terms: re(##"(?<![\p{L}\p{N}])(?:sd[\s-]+alcohol(?:[\s-]+\d+(?:[\s-]?[a-c])?)?|alcohol[\s-]+denatured|denatured[\s-]+alcohol|alcohol[\s-]+denat|ethyl[\s-]+alcohol|ethanol|alcohol|alkohol|alcool)(?![\p{L}\p{N}])"##),
             except: re(##"(?<!\p{L})(?:(?!ethyl\s)\p{L}*(?:yl|yll?ic|lin|enol)|polyvinyl|sugar|fatty|wool|wax)[\s-]+alcohols?(?!\p{L})"##)),
        Rule(level: .doubtful, isAnimal: true, reasonKey: "beauty.gelatine",
             terms: re(##"(?<![\p{L}\p{N}])(?:collagen[\s-]+amino[\s-]+acids|keratin[\s-]+amino[\s-]+acids|hydroly[sz]ed[\s-]+collagen|hydroly[sz]ed[\s-]+elastin|hydroly[sz]ed[\s-]+keratin|\p{L}\p{L}*[\s-]?collagen|hydrolyzed[\s-]+gelatin|reticulin|collagene|gelatine|gelatina|keratine|elastine|gelatin|elastin|keratin)(?![\p{L}\p{N}])"##),
             except: re(##"(?<![\p{L}\p{N}])(?:marine[\s-]+collagen|vegan[\s-]+collagen|plant[\s-]+collagen|fish[\s-]+collagen|plant[\s-]+keratin|vegan[\s-]+keratin)(?![\p{L}\p{N}])"##)),
        Rule(level: .doubtful, isAnimal: true, reasonKey: "beauty.placenta",
             terms: re(##"(?<![\p{L}\p{N}])(?:placental[\s-]+extract|placental[\s-]+protein|placental[\s-]+enzymes|umbilical[\s-]+extract|placenta[\s-]+extract|amniotic[\s-]+fluid|serum[\s-]+albumin|placenta|blood)(?![\p{L}\p{N}])"##),
             except: re(##"(?<![\p{L}\p{N}])(?:blood[\s-]+orange[\s-]+oil|blood[\s-]+orange)(?![\p{L}\p{N}])"##)),
        Rule(level: .doubtful, isAnimal: true, reasonKey: "reason.animalFat",
             terms: re(##"(?<![\p{L}\p{N}])(?:potassium[\s-]+tallowate|sodium[\s-]+tallowate|dromiceius[\s-]+oil|\p{L}*tallow\p{L}*|adeps[\s-]+bovis|mustela[\s-]+oil|ostrich[\s-]+oil|bone[\s-]+marrow|marrow[\s-]+oil|horse[\s-]+oil|horse[\s-]+fat|mink[\s-]+oil|emu[\s-]+oil|equus\p{L}*|tallow|suet)(?![\p{L}\p{N}])"##),
             except: nil),
        Rule(level: .doubtful, isAnimal: true, reasonKey: "reason.carmine",
             terms: re(##"(?<![\p{L}\p{N}])(?:natural[\s-]+red[\s-]+4|carminic[\s-]+acid|coccus[\s-]+cacti|ci[\s-]?75470|cochineal|carmine|carmin|e120)(?![\p{L}\p{N}])"##),
             except: nil),
        Rule(level: .doubtful, isAnimal: true, reasonKey: "reason.shellac",
             terms: re(##"(?<![\p{L}\p{N}])(?:shellac)(?![\p{L}\p{N}])"##),
             except: nil),
        Rule(level: .doubtful, isAnimal: true, reasonKey: "beauty.snail",
             terms: re(##"(?<![\p{L}\p{N}])(?:snail[\s-]+secretion[\s-]+filtrate|helix[\s-]+aspersa[\s-]+muller|helix[\s-]+aspersa|snail[\s-]+mucin|snail)(?![\p{L}\p{N}])"##),
             except: nil),
        Rule(level: .doubtful, isAnimal: true, reasonKey: "beauty.secretion",
             terms: re(##"(?<![\p{L}\p{N}])(?:castor[\s-]+fiber|castoreum|civet|musk)(?![\p{L}\p{N}])"##),
             except: re(##"(?<![\p{L}\p{N}])(?:synthetic[\s-]+musk|musk[\s-]+ketone|musk[\s-]+mallow|white[\s-]+musk|musk[\s-]+rose)(?![\p{L}\p{N}])"##)),
        Rule(level: .doubtful, isAnimal: true, reasonKey: "reason.cysteine",
             terms: re(##"(?<![\p{L}\p{N}])(?:acetyl[\s-]+cysteine|l[\s-]+cysteine|cysteine|cystine)(?![\p{L}\p{N}])"##),
             except: nil),
        Rule(level: .doubtful, isAnimal: true, reasonKey: "beauty.fat",
             terms: re(##"(?<![\p{L}\p{N}])(?:\p{L}+[\s-]+stearate(?:[\s-]+(?:se|citrate))?|peg[\s-]?\d+[\s-]+stearate|polysorbate(?:[\s-]?\d+)?|glycerine[\s-]+vegetale|glyceryl[\s-]+oleate|sorbitan[\s-]+oleate|palmitic[\s-]+acid|myristic[\s-]+acid|stearic[\s-]+acid|oleic[\s-]+acid|glycerine|glycerin|glycerol|stearate)(?![\p{L}\p{N}])"##),
             except: re(##"(?<![\p{L}\p{N}])(?:vegetable[\s-]+stearic[\s-]+acid|vegetable[\s-]+glycerine|vegetable[\s-]+glycerin|vegetable[\s-]+glycerol|glycerine[\s-]+vegetale|glycerin[\s-]+vegetable|plant[\s-]+glycerin)(?![\p{L}\p{N}])"##)),
        Rule(level: .note, isAnimal: false, reasonKey: "beauty.wool",
             terms: re(##"(?<![\p{L}\p{N}])(?:lanolin[\s-]+alcohol|lanolin[\s-]+oil|adeps[\s-]+lanae|wool[\s-]+wax|cholesterol|lanolin|laneth)(?![\p{L}\p{N}])"##),
             except: nil),
        Rule(level: .note, isAnimal: false, reasonKey: "beauty.bee",
             terms: re(##"(?<![\p{L}\p{N}])(?:mel[\s-]+extract|royal[\s-]+jelly|cera[\s-]+flava|cera[\s-]+alba|propolis|beeswax|honey|mel)(?![\p{L}\p{N}])"##),
             except: nil),
        Rule(level: .note, isAnimal: false, reasonKey: "beauty.perfume",
             terms: re(##"(?<![\p{L}\p{N}])(?:fragrance|perfume|parfum|aroma)(?![\p{L}\p{N}])"##),
             except: re(##"(?<![\p{L}\p{N}])(?:fragrance[\s-]+free|perfume[\s-]+free|parfum[\s-]+free)(?![\p{L}\p{N}])"##)),
    ]
    static let onlyBeauty = re(##"(?<!\p{L})(?:parfum|petrolatum|paraffinum liquidum|dimethicone|cyclopentasiloxane|\p{L}*siloxane|\p{L}+icone|\p{L}+icone copolymer|phenoxyethanol|ethylhexylglycerin|panthenol|\p{L}{2,}paraben|(?:sodium|ammonium) (?:laureth|lauryl|coco|myreth)[\s-]sulph?f?ate|\p{L}*laureth|\p{L}+eth-\d+|cocamidopropyl betaine|cocamide \p{L}+|coco-glucoside|decyl glucoside|lauryl glucoside|cetyl alcohol|cetearyl alcohol|stearyl alcohol|behenyl alcohol|benzyl alcohol|butylene glycol|pentylene glycol|hexanediol|caprylyl glycol|caprylic\/capric triglyceride|caprylyl?|carbomer|acrylates|limonene|linalool|citronellol|geraniol|coumarin|hexyl cinnamal|alpha-isomethyl ionone|disodium edta|tetrasodium edta|polyquaternium-?\d*|peg-\d+|ppg-\d+|butyrospermum parkii|simmondsia chinensis|avobenzone|octocrylene|ethylhexyl \p{L}+|homosalate|triethanolamine|methylisothiazolinone|methylchloroisothiazolinone|sodium cocoyl \p{L}+|sodium (?:palmate|tallowate|palm kernelate)|aluminum chlorohydrate|aluminium chlorohydrate|alcohol denat|tocopheryl acetate|snail secretion filtrate|isopropyl (?:myristate|palmitate)|cera alba|adeps suillus)(?!\p{L})"##)
    static let alsoCommon = re(##"(?<!\p{L})(?:aqua|water|eau|mica|glycerin|glyceryl|propylene glycol|citric acid|sodium|potassium|xanthan gum|tocopherol|extract|oil|seed|fruit|leaf|butter|niacinamide|betaine|titanium dioxide|allantoin|urea|kaolin|silica|talc|squalane|lecithin|sodium hyaluronate|hyaluronic acid|zinc oxide|ci \d{5}|acid|chloride|hydroxide|fragrance|perfume|lanolin|beeswax|keratin|collagen|alcohol)(?!\p{L})"##)
    static let oral = re(##"(?<!\p{L})(?:tooth[\s-]?paste|mouth[\s-]?wash|mouth rinse|dentifrice|dentifricio|zahnpasta|mundspulung|(?:sodium )?monofluorophosphate|stannous fluoride|cetylpyridinium chloride|chlorhexidine(?: digluconate| gluconate)?)(?!\p{L})"##)
    static let oralWords = ["معجون اسنان", "معجون الاسنان", "غسول الفم", "غسول فم", "ٹوته پيسٹ", "ماوته واش"]
    static let oralHints = [re(##"hydrated silica"##), re(##"sodium fluoride"##), re(##"sodium (?:lauryl|laureth|coco)[\s-]?sul(?:ph|f)ate"##), re(##"poloxamer"##), re(##"eucalyptol|thymol|methyl salicylate"##), re(##"salvadora persica"##), re(##"calcium sodium phosphosilicate"##)]
    static let perfume = re(##"(?<!\p{L})(?:parfum|perfume|fragrance|eau de (?:toilette|parfum|cologne))(?!\p{L})"##)
    static let vegan = re(##"(?<![\p{L}\p{N}])(?:نباتي[\s-]+صرف|vegane|vegano|vegan)(?![\p{L}\p{N}])"##)
}

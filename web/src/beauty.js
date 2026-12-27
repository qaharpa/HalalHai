// Checks for skin care, make-up, perfume and toiletries. These are separate from the food rules on purpose:
// the ingredients have different names, and rulings on things that aren't eaten can differ.
// They have not been reviewed by a scholar yet.
import { normalize, ranges, mask, isNegated, claimsHalal, lineClaimsHalal, saysNotHalal } from "./engine.js";

const words = (list) => new RegExp(`(?<![\\p{L}\\p{N}])(?:${list.map((w) => w.replace(/ /g, "[\\s-]+").replace(/\*/g, "\\p{L}*")).sort((a, b) => b.length - a.length).join("|")})(?![\\p{L}\\p{N}])`, "gu");

// `animal` marks a doubt that is settled when the product is vegan.
const RULES = [
  { level: "haram", key: "reason.pork", terms: words(["pork", "porcine", "pig", "swine", "lard", "adeps suillus", "suillus", "sus scrofa", "porc", "schwein*", "cerdo", "suino", "babi", "domuz", "خنزير"]) },
  { level: "doubtful", key: "beauty.alcohol", terms: words(["alcohol denat", "alcohol denatured", "denatured alcohol", "sd alcohol(?:[\\s-]+\\d+(?:[\\s-]?[a-c])?)?", "ethyl alcohol", "ethanol", "alcohol", "alcool", "alkohol"]),
    // Fatty and other alcohols that aren't drinking alcohol, such as cetyl and benzyl alcohol.
    except: /(?<!\p{L})(?:(?!ethyl\s)\p{L}*(?:yl|yll?ic|lin|enol)|polyvinyl|sugar|fatty|wool|wax)[\s-]+alcohols?(?!\p{L})/gu },
  { level: "doubtful", animal: true, key: "beauty.gelatine", terms: words(["gelatin", "gelatine", "hydrolyzed gelatin", "\\p{L}*[\\s-]?collagen", "hydroly[sz]ed collagen", "elastin", "hydroly[sz]ed elastin", "keratin", "hydroly[sz]ed keratin", "keratin amino acids", "collagen amino acids", "reticulin", "gelatina", "collagene", "keratine", "elastine"]),
    except: words(["marine collagen", "fish collagen", "vegan collagen", "plant collagen", "plant keratin", "vegan keratin"]) },
  { level: "doubtful", animal: true, key: "beauty.placenta", terms: words(["placenta", "placental extract", "placental protein", "placental enzymes", "placenta extract", "amniotic fluid", "umbilical extract", "serum albumin", "blood"]), except: words(["blood orange", "blood orange oil"]) },
  { level: "doubtful", animal: true, key: "reason.animalFat", terms: words(["tallow", "sodium tallowate", "potassium tallowate", "*tallow*", "adeps bovis", "suet", "mink oil", "mustela oil", "emu oil", "dromiceius oil", "ostrich oil", "horse oil", "horse fat", "equus*", "bone marrow", "marrow oil"]) },
  { level: "doubtful", animal: true, key: "reason.carmine", terms: words(["carmine", "carminic acid", "cochineal", "coccus cacti", "natural red 4", "ci[\\s-]?75470", "e120", "carmin"]) },
  { level: "doubtful", animal: true, key: "reason.shellac", terms: words(["shellac"]) },
  { level: "doubtful", animal: true, key: "beauty.snail", terms: words(["snail", "snail secretion filtrate", "snail mucin", "helix aspersa", "helix aspersa muller"]) },
  { level: "doubtful", animal: true, key: "beauty.secretion", terms: words(["musk", "civet", "castoreum", "castor fiber"]), except: words(["musk rose", "white musk", "synthetic musk", "musk ketone", "musk mallow"]) },
  { level: "doubtful", animal: true, key: "reason.cysteine", terms: words(["cysteine", "cystine", "l cysteine", "acetyl cysteine"]) },
  { level: "doubtful", animal: true, key: "beauty.fat", terms: words(["glycerin", "glycerine", "glycerol", "stearic acid", "palmitic acid", "oleic acid", "myristic acid", "\\p{L}+ stearate(?:[\\s-]+(?:se|citrate))?", "stearate", "polysorbate(?:[\\s-]?\\d+)?", "glyceryl oleate", "sorbitan oleate", "peg[\\s-]?\\d+ stearate", "glycerine vegetale"]),
    except: words(["vegetable glycerin", "vegetable glycerine", "vegetable glycerol", "plant glycerin", "glycerine vegetale", "glycerin vegetable", "vegetable stearic acid"]) },
  { level: "note", key: "beauty.wool", terms: words(["lanolin", "lanolin alcohol", "lanolin oil", "wool wax", "laneth", "adeps lanae", "cholesterol"]) },
  { level: "note", key: "beauty.bee", terms: words(["beeswax", "cera alba", "cera flava", "honey", "mel", "mel extract", "propolis", "royal jelly"]) },
  { level: "note", key: "beauty.perfume", terms: words(["parfum", "perfume", "fragrance", "aroma"]), except: words(["fragrance free", "perfume free", "parfum free"]) },
];

// Names used on cosmetics labels everywhere, and hardly ever on food.
const ONLY_BEAUTY = /(?<!\p{L})(?:parfum|petrolatum|paraffinum liquidum|dimethicone|cyclopentasiloxane|\p{L}*siloxane|\p{L}+icone|\p{L}+icone copolymer|phenoxyethanol|ethylhexylglycerin|panthenol|\p{L}{2,}paraben|(?:sodium|ammonium) (?:laureth|lauryl|coco|myreth)[\s-]sulph?f?ate|\p{L}*laureth|\p{L}+eth-\d+|cocamidopropyl betaine|cocamide \p{L}+|coco-glucoside|decyl glucoside|lauryl glucoside|cetyl alcohol|cetearyl alcohol|stearyl alcohol|behenyl alcohol|benzyl alcohol|butylene glycol|pentylene glycol|hexanediol|caprylyl glycol|caprylic\/capric triglyceride|caprylyl?|carbomer|acrylates|limonene|linalool|citronellol|geraniol|coumarin|hexyl cinnamal|alpha-isomethyl ionone|disodium edta|tetrasodium edta|polyquaternium-?\d*|peg-\d+|ppg-\d+|butyrospermum parkii|simmondsia chinensis|avobenzone|octocrylene|ethylhexyl \p{L}+|homosalate|triethanolamine|methylisothiazolinone|methylchloroisothiazolinone|sodium cocoyl \p{L}+|sodium (?:palmate|tallowate|palm kernelate)|aluminum chlorohydrate|aluminium chlorohydrate|alcohol denat|tocopheryl acetate|snail secretion filtrate|isopropyl (?:myristate|palmitate)|cera alba|adeps suillus)(?!\p{L})/gu;
const ALSO_COMMON = /(?<!\p{L})(?:aqua|water|eau|mica|glycerin|glyceryl|propylene glycol|citric acid|sodium|potassium|xanthan gum|tocopherol|extract|oil|seed|fruit|leaf|butter|niacinamide|betaine|titanium dioxide|allantoin|urea|kaolin|silica|talc|squalane|lecithin|sodium hyaluronate|hyaluronic acid|zinc oxide|ci \d{5}|acid|chloride|hydroxide|fragrance|perfume|lanolin|beeswax|keratin|collagen|alcohol)(?!\p{L})/gu;
const kinds = (regex, text) => new Set(text.match(regex) ?? []).size;

// Toothpaste and mouthwash. The first kind is enough alone. The others also turn up in vitamins or sweets, so two different ones are needed.
const ORAL = /(?<!\p{L})(?:tooth[\s-]?paste|mouth[\s-]?wash|mouth rinse|dentifrice|dentifricio|zahnpasta|mundspulung|(?:sodium )?monofluorophosphate|stannous fluoride|cetylpyridinium chloride|chlorhexidine(?: digluconate| gluconate)?)(?!\p{L})/u;
const ORAL_ARABIC_URDU = ["معجون أسنان", "معجون الأسنان", "غسول الفم", "غسول فم", "ٹوتھ پیسٹ", "ماؤتھ واش"].map(normalize);
const ORAL_HINTS = [/hydrated silica/u, /sodium fluoride/u, /sodium (?:lauryl|laureth|coco)[\s-]?sul(?:ph|f)ate/u, /poloxamer/u, /eucalyptol|thymol|methyl salicylate/u, /salvadora persica/u, /calcium sodium phosphosilicate/u];
const isOral = (text) => ORAL.test(text) || ORAL_ARABIC_URDU.some((w) => text.includes(w)) || ORAL_HINTS.filter((r) => r.test(text)).length >= 2;

/** Two names only found on cosmetics is enough. Food is the default, because its rules are stricter. */
export function looksLikeBeauty(raw) {
  const text = normalize(raw ?? "");
  // Perfume labels can be very short, such as "Alcohol, Fragrance, Water".
  return kinds(ONLY_BEAUTY, text) >= 2 || isOral(text) || (PERFUME.test(text) && /(?<!\p{L})(?:alcohol|ethanol|alcool)(?!\p{L})/u.test(text));
}
const PERFUME = /(?<!\p{L})(?:parfum|perfume|fragrance|eau de (?:toilette|parfum|cologne))(?!\p{L})/u;

/** Can the names on this list be recognised at all? If not, nothing can be said about it. */
export function isBeautyList(raw) {
  const text = normalize(raw ?? "");
  const only = kinds(ONLY_BEAUTY, text) + (PERFUME.test(text) && !/(?<!\p{L})parfum(?!\p{L})/u.test(text) ? 1 : 0) + (isOral(text) ? 1 : 0), common = kinds(ALSO_COMMON, text);
  const parts = text.split(/[,،;•·]/).filter((p) => /\p{L}{2}/u.test(p)).length;
  return only >= 1 && only + common >= Math.max(1, parts / 4) || common >= 2 && common >= parts / 3;
}

export const VEGAN = words(["vegan", "vegane", "vegano", "نباتي صرف"]);
const filled = (s) => (s && s.trim() ? s.trim() : null);
const RANK = { note: 0, doubtful: 1, haram: 2 };

export function analyzeBeauty(input) {
  const ingredients = filled(input.ingredients), other = [input.productName, input.packText].map(filled).filter(Boolean).join(" . ");
  const all = normalize(`${ingredients ?? ""} . ${other}`);
  const vegan = input.vegan === true || ranges(VEGAN, all).some((r) => !isNegated(r, all) && !/^\s*(?:collagen|keratin)/u.test(all.slice(r[1])));

  const found = [];
  for (const [text, isList] of [[normalize(ingredients ?? ""), true], [normalize(other), false]]) {
    for (const rule of RULES) {
      if (!isList && rule.level === "note") continue;
      for (const range of ranges(rule.terms, mask(rule.except, text))) {
        if (isNegated(range, text)) continue;
        const term = text.slice(...range).trim();
        found.push(rule.animal && vegan ? { level: "note", term, reasonKey: "beauty.vegan" } : { level: rule.level, term, reasonKey: rule.key });
      }
    }
  }
  const seen = new Set();
  const findings = found.sort((a, b) => RANK[b.level] - RANK[a.level]).filter((f) => { const id = `${f.reasonKey}|${f.term}`; return !seen.has(id) && seen.add(id); });

  const verdict = (status, summaryKey, list = findings) => ({ status, summaryKey, findings: list });
  const certified = input.certifiedHalal || claimsHalal(other) || lineClaimsHalal(ingredients ?? "");
  if (findings.some((f) => f.level === "haram")) return verdict("haram", certified ? "summary.conflict" : "summary.haram");
  if (saysNotHalal(`${other} . ${ingredients ?? ""}`)) return verdict("haram", "summary.notHalal");
  if (certified) return verdict("halal", input.certifiedHalal ? "summary.certified" : "summary.claim", findings.map((f) => ({ ...f, level: "note" })));
  if (findings.some((f) => f.level === "doubtful")) return verdict("doubtful", "beauty.doubtful");
  if (ingredients) {
    if (input.readable === false) return verdict("unknown", "summary.unreadable");
    if (!isBeautyList(ingredients)) return verdict("unknown", "beauty.unrecognised");
    return verdict("halal", "summary.clean");
  }
  return verdict("unknown", input.source === "barcode" ? "summary.noIngredients" : "summary.unknown");
}

/** For web/tools/export-beauty.mjs, which copies these lists into the iPhone app. */
export const LISTS = { RULES, ONLY_BEAUTY, ALSO_COMMON, ORAL, ORAL_ARABIC_URDU, ORAL_HINTS, PERFUME, VEGAN };

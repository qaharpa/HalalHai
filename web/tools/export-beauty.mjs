// Copies the cosmetics rules from web/src/beauty.js into the iPhone app, and writes answers for its tests.
//   node web/tools/export-beauty.mjs
import { build } from "esbuild";
import { writeFileSync } from "node:fs";
const out = await build({ stdin: { contents: 'export * from "./beauty.js";', resolveDir: new URL("../src", import.meta.url).pathname }, bundle: true, format: "esm", write: false, loader: { ".json": "json" } });
const { LISTS, analyzeBeauty, looksLikeBeauty } = await import("data:text/javascript;base64," + Buffer.from(out.outputFiles[0].text).toString("base64"));
const raw = (regex) => `##"${regex.source}"##`;
const lines = LISTS.RULES.map((r) => `        Rule(level: .${r.level}, isAnimal: ${r.animal === true}, reasonKey: "${r.key}",\n             terms: re(${raw(r.terms)}),\n             except: ${r.except ? `re(${raw(r.except)})` : "nil"}),`);
writeFileSync(new URL("../../HalalLens/Core/BeautyRules.swift", import.meta.url), `import Foundation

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
${lines.join("\n")}
    ]
    static let onlyBeauty = re(${raw(LISTS.ONLY_BEAUTY)})
    static let alsoCommon = re(${raw(LISTS.ALSO_COMMON)})
    static let oral = re(${raw(LISTS.ORAL)})
    static let oralWords = [${LISTS.ORAL_ARABIC_URDU.map((w) => JSON.stringify(w)).join(", ")}]
    static let oralHints = [${LISTS.ORAL_HINTS.map((r) => `re(${raw(r)})`).join(", ")}]
    static let perfume = re(${raw(LISTS.PERFUME)})
    static let vegan = re(${raw(LISTS.VEGAN)})
}
`);
const cases = [
  ["Aqua, Glycerin, Cetearyl Alcohol, Dimethicone, Phenoxyethanol, Parfum"], ["Alcohol Denat., Aqua, Parfum, Limonene, Linalool", "Eau de Parfum"], ["Alcohol, Fragrance, Water"],
  ["Aqua, Snail Secretion Filtrate, Butylene Glycol, Betaine, 1,2-Hexanediol, Panthenol"], ["Aqua, Hydrolyzed Collagen, Butylene Glycol, Phenoxyethanol, Carbomer"], ["Aqua, Marine Collagen, Butylene Glycol, Phenoxyethanol, Carbomer"],
  ["Aqua, Stearic Acid, Glyceryl Stearate, Phenoxyethanol, Dimethicone", "Vegan day cream"], ["Sodium Tallowate, Sodium Palm Kernelate, Aqua, Parfum, Glycerin"], ["Adeps Suillus, Aqua, Parfum, Glycerin"],
  ["Ricinus Communis Seed Oil, Cera Alba, Carmine, Lanolin, Mica, CI 75470, Parfum", "Lipstick"], ["Aqua, Sorbitol, Hydrated Silica, Sodium Lauryl Sulfate, Sodium Fluoride, Aroma", "Toothpaste"], ["معجون أسنان: ماء، سوربيتول، غليسرين"],
  ["Water, Sodium Laureth Sulfate, Cocamidopropyl Betaine, Sodium Chloride, Fragrance, Hydrolyzed Keratin"], ["Aqua, Benzyl Alcohol, Cetyl Alcohol, Dimethicone, Panthenol", "HALAL"], ["Sugar, salt, flour, milk"], ["Petrolatum"], ["Paraffinum Liquidum, Parfum"],
  ["Aqua, Glycerin, Alcohol free, Dimethicone, Carbomer, Phenoxyethanol", "Alcohol free toner"], ["Potatoes, sunflower oil, bacon, salt"], ["Butyrospermum Parkii Butter, Simmondsia Chinensis Seed Oil, Tocopherol, Lanolin, Mel Extract"], ["Musk, Civet, Alcohol, Parfum", "Attar"],
  ["Aqua, Placental Protein, Phenoxyethanol, Carbomer, Serum Albumin"], ["", "Night cream"], ["xqz, bnm, wert, dfgh, cvbn"],
].map(([ingredients, name]) => { const v = analyzeBeauty({ ingredients, productName: name, source: "label" }); return { ingredients, name: name ?? null, looks: looksLikeBeauty(ingredients), status: v.status, summaryKey: v.summaryKey, findings: v.findings.map((f) => `${f.level}|${f.term}|${f.reasonKey}`) }; });
writeFileSync(new URL("../../CoreTests/beauty-answers.json", import.meta.url), JSON.stringify(cases, null, 1) + "\n");
console.log("rules", LISTS.RULES.length, "answers", cases.length, cases.map((c) => c.status + (c.looks ? "*" : "")).join(" "));

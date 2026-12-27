// Checks the web app gives the same answers as the iPhone app. Run with: npm test
import { build } from "esbuild";
import { mkdtemp, readFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";
import assert from "node:assert/strict";

const here = import.meta.dirname, out = await mkdtemp(join(tmpdir(), "halalhai-"));
await build({ entryPoints: { engine: join(here, "../src/engine.js"), language: join(here, "../src/language.js") }, bundle: true, format: "esm", outdir: out, outExtension: { ".js": ".mjs" } });
const engine = await import(join(out, "engine.mjs")), language = await import(join(out, "language.mjs"));

test("same answers as the iPhone app", async () => {
  for (const c of JSON.parse(await readFile(join(here, "iphone-answers.json")))) {
    const v = engine.analyze(c.input), name = JSON.stringify(c.input.ingredients);
    assert.equal(v.status, c.status, name);
    assert.equal(v.summaryKey, c.summaryKey, name);
    assert.deepEqual(v.findings.map((f) => [f.level, f.term, f.reasonKey]), c.findings, name);
    assert.deepEqual(engine.dietAlerts(c.input, engine.NEEDS).map((a) => [a.need, a.term, a.isTrace ? "trace" : "contains"]), c.alerts, name);
    assert.equal(engine.looksLikeIngredients(c.input.ingredients ?? ""), c.isList, name);
  }
});

test("Open Food Facts marks make no difference", () => {
  assert.equal(engine.withoutMarks("Nuts (_Peanuts_ 22%), _Soy_ Protein, _milk_powder"), "Nuts (Peanuts 22%), Soy Protein, milk powder");
  const ask = (ingredients) => engine.analyze({ source: "label", ingredients, readable: true, languageSupported: true });
  for (const text of ["sugar, _fish_ gelatine", "sugar, _pork_ gelatine", "free from _pork_, sugar", "_milk_, _wine_ vinegar", "_wheat_ flour, _beer_"]) assert.deepEqual(ask(text), ask(text.replaceAll("_", "")), text);
});

test("barcodes and QR codes", () => {
  const p = engine.parseCode;
  assert.deepEqual(p("9300675024235"), { product: "9300675024235" });
  assert.deepEqual(p("9300675024236"), {});
  assert.deepEqual(p("04252614"), { product: "042100005264" });
  assert.deepEqual(p("https://id.gs1.org/01/09506000134352?17=250101"), { product: "9506000134352" });
  assert.deepEqual(p("(01)09506000134352"), { product: "9506000134352" });
  assert.deepEqual(p("https://example.com/x"), { website: "https://example.com/x" });
  assert.deepEqual(p("javascript:alert(1)"), {});
  assert.deepEqual(p("hello"), {});
});

test("languages the rules cover", () => {
  for (const text of ["Water, sugar, salt, citric acid, natural flavour, colour", "INGREDIENTS: Oats, raisins, almonds, honey, salt", "Potatoes, sunflower oil, sea salt",
    "Farine de blé, sucre, huile de colza, sel", "Zucker, Weizenmehl, Palmöl, Kakaobutter, Salz", "Harina de trigo, azúcar, aceite de girasol, sal", "Farina di frumento, zucchero, olio di girasole, sale",
    "Tarwebloem, suiker, zonnebloemolie, zout", "Buğday unu, şeker, ayçiçek yağı, tuz", "Tepung terigu, gula, minyak kelapa sawit, garam", "Tepung gandum, gula, minyak sawit, garam",
    "المكونات: ماء، سكر، ملح، زيت نباتي", "پانی، چینی، نمک، خوردنی تیل", "Chickpeas (48%), water, tahini (sesame seeds), garlic, lemon juice, salt",
    "Wheat flour, vegetable oil (palm), sugar, barley malt extract, raising agents (ammonium bicarbonate, sodium bicarbonate), salt, emulsifier (soy lecithin)"]) assert.equal(language.isSupported(text), true, text);
});

test("other languages are never passed as halal", () => {
  for (const text of ["Mąka pszenna, cukier, tłuszcz wieprzowy, sól", "woda, cukier, żelatyna, sól", "Farinha de trigo, açúcar, toucinho, sal", "Vetemjöl, socker, fläsk, salt", "Hvedemel, sukker, svinekød, salt",
    "Vehnäjauho, sokeri, sianliha, suola", "Búzaliszt, cukor, sertészsír, só", "Făină de grâu, zahăr, untură de porc, sare", "Pšeničná mouka, cukr, vepřové sádlo, sůl", "Bột mì, đường, thịt heo, muối",
    "Мука, сахар, свинина, соль", "小麦粉、砂糖、豚肉、食塩", "แป้งสาลี น้ำตาล หมู เกลือ", "Pšenično brašno, šećer, svinjska mast, sol", "Tubig, asukal, baboy, asin", "آرد، شکر، نمک، روغن", "गेहूं, चीनी, नमक, सूअर"]) {
    const v = engine.analyze({ source: "label", ingredients: text, readable: true, languageSupported: language.isSupported(text) });
    assert.notEqual(v.status, "halal", text);
  }
});

test("misread words", () => {
  for (const text of ["sugar, gelat1ne, salt", "sugar, gelatme, bacan", "water, p0rk"]) assert.equal(language.hasNearMiss(text), true, text);
  for (const text of ["Water, sugar, gelatine, bacon", "Glucose syrup, natural flavours, colours (120, 133)", "Potatoes, sunflower oil, sea salt", "Wheat flour, yeast, vegetable oil"]) assert.equal(language.hasNearMiss(text), false, text);
});

test("skin care", async () => {
  await build({ entryPoints: { beauty: join(here, "../src/beauty.js") }, bundle: true, format: "esm", outdir: out, outExtension: { ".js": ".mjs" } });
  const { analyzeBeauty, looksLikeBeauty } = await import(join(out, "beauty.mjs"));
  const run = (ingredients, more = {}) => analyzeBeauty({ source: "label", ingredients, readable: true, ...more });
  const base = "Aqua, Butylene Glycol, Dimethicone, Carbomer, Phenoxyethanol, Panthenol";
  const expect = (text, status, key, more) => {
    const v = run(text, more);
    assert.equal(v.status, status, `${text} ${JSON.stringify(v)}`);
    if (key) assert.ok(v.findings.some((f) => f.reasonKey === key), `${text} ${JSON.stringify(v)}`);
  };
  expect(base, "halal");
  expect(`${base}, Cetyl Alcohol, Cetearyl Alcohol, Benzyl Alcohol, Stearyl Alcohol, Phenethyl Alcohol, Behenyl Alcohol, Lanolin Alcohol, Polyvinyl Alcohol`, "halal", "beauty.wool");
  for (const a of ["Alcohol Denat.", "Alcohol", "SD Alcohol 40-B", "Ethanol", "Denatured Alcohol", "Ethyl Alcohol"]) expect(`${base}, ${a}, Parfum`, "doubtful", "beauty.alcohol");
  expect(`${base}, alcohol-free`, "halal");
  expect(`${base}, Glycerin`, "doubtful", "beauty.fat");
  expect(`${base}, Glyceryl Stearate, Stearic Acid`, "doubtful", "beauty.fat");
  expect(`${base}, Vegetable Glycerin`, "halal");
  expect(`${base}, Glycerin, Stearic Acid`, "halal", "beauty.vegan", { vegan: true });
  expect(`${base}, Glycerin`, "halal", "beauty.vegan", { productName: "Vegan day cream" });
  expect(`${base}, Glycerin`, "doubtful", "beauty.fat", { productName: "Not vegan cream" });
  expect(`${base}, Glycerin, Alcohol Denat.`, "doubtful", "beauty.alcohol", { vegan: true });
  expect(`${base}, Hydrolyzed Collagen`, "doubtful", "beauty.gelatine");
  expect(`${base}, Hydrolyzed Keratin`, "doubtful", "beauty.gelatine");
  expect(`${base}, CI 75470`, "doubtful", "reason.carmine");
  expect(`${base}, Snail Secretion Filtrate`, "doubtful", "beauty.snail");
  expect("Sodium Tallowate, Aqua, Sodium Chloride, Parfum", "doubtful", "reason.animalFat");
  expect(`${base}, Adeps Suillus`, "haram", "reason.pork", { vegan: true });
  expect(`${base}, Porcine Collagen`, "haram", "reason.pork");
  expect(`${base}, Glycerin\nHALAL CERTIFIED`, "halal");
  expect("Вода, глицерин, свиной жир, отдушка", "unknown");
  expect("woda, wyciąg z łoju, zapach, barwnik", "unknown");
  expect(base, "unknown", null, { readable: false });
  for (const text of [base, "Aqua, Sodium Laureth Sulfate, Cocamidopropyl Betaine, Sodium Chloride, Parfum", "Petrolatum, Paraffinum Liquidum"]) assert.equal(looksLikeBeauty(text), true, text);
  expect(`${base}, Hedera Helix Leaf Extract, Pigment, Isopropyl Alcohol`, "halal");
  expect(`${base}, Polysorbate 60`, "doubtful", "beauty.fat");
  // Perfume
  for (const text of ["Alcohol, Fragrance, Water", "Alcohol Denat., Parfum (Fragrance), Aqua, Limonene, Linalool, Coumarin, Geraniol", "SD Alcohol 40-B, Water, Perfume"]) {
    assert.equal(looksLikeBeauty(text), true, text);
    expect(text, "doubtful", "beauty.alcohol");
  }
  expect("Parfum, Isopropyl Myristate, Limonene, Linalool", "halal", "beauty.perfume");
  expect("Alcohol Denat., Parfum, Civet", "doubtful", "beauty.secretion");
  assert.equal(looksLikeBeauty("Sugar, wine, alcohol, natural flavour"), false);
  // Toothpaste and mouthwash
  for (const [text, status] of [
    ["Aqua, Hydrated Silica, Sorbitol, Glycerin, Sodium Lauryl Sulfate, Aroma, Cellulose Gum, Sodium Saccharin, Sodium Fluoride, CI 77891", "doubtful"],
    ["Sorbitol, Aqua, Hydrated Silica, Sodium Lauryl Sulfate, PEG-32, Aroma, Cellulose Gum, Sodium Fluoride, Sodium Saccharin", "halal"],
    ["Calcium Carbonate, Water, Sorbitol, Hydrated Silica, Sodium Lauryl Sulphate, Flavour, Clove Oil, Mint, Xanthan Gum", "halal"],
    ["Active: Sodium Monofluorophosphate 0.76%. Calcium Carbonate, Water, Glycerin, Sodium Lauryl Sulfate, Flavour, Tetrasodium Pyrophosphate", "doubtful"],
    ["Calcium Carbonate, Sorbitol, Water, Hydrated Silica, Glycerin, Salvadora Persica Extract, Flavour, Sodium Silicate", "doubtful"],
    ["Water, Alcohol, Sorbitol, Poloxamer 407, Benzoic Acid, Sodium Saccharin, Flavour, Eucalyptol, Menthol, Thymol", "doubtful"],
    ["Aqua, Glycerin, Propylene Glycol, Sorbitol, Poloxamer 407, Aroma, Cetylpyridinium Chloride, Sodium Fluoride, Sodium Saccharin", "doubtful"],
    ["Toothpaste ingredients: calcium carbonate, water, pork gelatine", "haram"],
  ]) { assert.equal(looksLikeBeauty(text), true, text); assert.equal(analyzeBeauty({ source: "label", ingredients: text, readable: true }).status, status, text); }
  for (const text of ["معجون أسنان: ماء، جلسرين", "غسول الفم: ماء، كحول", "ٹوتھ پیسٹ: پانی، گلیسرین", "ماؤتھ واش: پانی، الکحل"]) assert.equal(looksLikeBeauty(text), true, text);
  for (const text of ["Sugar, glucose syrup, menthol, eucalyptol, thymol, alcohol", "Egg white powder, sodium lauryl sulfate, wine", "Water, sodium fluoride", "Vitamin C, hydrated silica, gelatine, stearic acid"]) assert.equal(looksLikeBeauty(text), false, text);
  // Food must never slip into the gentler skin care rules.
  for (const c of JSON.parse(await readFile(join(here, "iphone-answers.json"))).slice(0, 81)) assert.equal(looksLikeBeauty(c.input.ingredients), false, c.input.ingredients);
  for (const text of ["Water, wine, glycerol, citric acid, xanthan gum, niacinamide, colour (E120), flavour", "Water, sugar, alcohol, glycerin, propylene glycol, titanium dioxide, vanilla extract", "Hydrolysed bovine collagen, hyaluronic acid, sodium hyaluronate, vitamin C, zinc oxide", "Sugar, glucose, gelatine, CI 14720, CI 42090, CI 19140", "Potatoes, oil, dimethylpolysiloxane, zinc oxide", "Vitamin C, gelatin, glycerin, magnesium stearate, silica, tocopherol"]) assert.equal(looksLikeBeauty(text), false, text);
});

test("the game", async () => {
  await build({ entryPoints: [join(here, "../src/game.js")], bundle: true, format: "esm", outfile: join(out, "game.mjs") });
  const { QUESTIONS, ROUND, newRound } = await import(join(out, "game.mjs"));
  const strings = { ...JSON.parse(await readFile(join(here, "../../HalalLens/Resources/Strings.json"))), ...JSON.parse(await readFile(join(here, "../src/strings-web.json"))) };
  const answers = QUESTIONS.map((q) => q.answer);
  assert.deepEqual(answers, [...Array(13).fill("halal"), ...Array(12).fill("doubtful"), ...Array(10).fill("haram")]);
  for (const q of QUESTIONS) {
    for (const row of [q.name, ...q.ingredients]) for (const l of ["en", "ar", "ur", "fr"]) assert.ok(row[l], `${q.name.en} ${l}`);
    assert.equal(q.why.length > 0, q.answer !== "halal", q.name.en);
    if (q.answer !== "halal") assert.ok(q.why.every((w) => w.level === q.answer && strings[w.reasonKey]), q.name.en);
  }
  let last = [];
  for (let i = 0; i < 200; i++) {
    const round = newRound(last);
    assert.equal(new Set(round).size, ROUND);
    assert.equal(round.filter((q) => last.includes(q)).length, 0);
    last = round;
  }
});

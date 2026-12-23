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

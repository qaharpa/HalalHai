// Decides whether a list is in a language the rules cover. If not, the app must say
// "Can't confirm", because an unknown word for pork would otherwise pass as halal.
import { normalize, letterCount } from "./engine.js";

/** Open Food Facts language codes that the rules have words for. */
export const COVERED = new Set(["en", "ar", "ur", "fr", "de", "es", "it", "nl", "tr", "id", "ms"]);

const list = (s) => new Set(s.trim().split(/\s+/).map(normalize));

// Everyday label words in the covered languages.
const KNOWN = list(`
  glyceryl ingredients contains water sugar salt flour wheat oil milk butter cream cheese egg eggs corn maize starch syrup glucose fructose dextrose maltodextrin acid citric lactic ascorbic yeast extract
  flavour flavours flavor flavors flavouring flavourings colour colours color natural vegetable sunflower palm canola rapeseed soybean soy soya lecithin emulsifier emulsifiers thickener stabiliser stabilizer
  preservative antioxidant sweetener cocoa chocolate vanilla rice oats oat barley potato potatoes tomato tomatoes onion garlic pepper spice spices herbs cumin turmeric paprika chilli chili ginger cinnamon
  vinegar mustard nuts almond almonds peanut peanuts cashew cashews hazelnuts sesame seeds fruit juice apple orange lemon grape raisins dates honey beans peas lentils chickpeas carrot spinach
  gelatine gelatin beef chicken lamb fish tuna salmon meat whey powder solids fibre protein vitamin vitamins minerals calcium iron sodium carbonate bicarbonate phosphate gum xanthan guar pectin
  carbonated concentrate dried whole wholegrain sea fat fats skim skimmed cultures rennet enzymes strawberry mango banana coconut tea coffee pasta noodles semolina
  eau sucre farine huile lait beurre oeuf oeufs amidon sirop arome aromes levure acide colorant emulsifiant conservateur epices tournesol colza cacao riz pomme tomate oignon poudre vinaigre
  wasser zucker salz weizenmehl mehl milch ei eier starke saure hefe gewurze palmol sonnenblumenol rapsol kakaobutter kakaomasse magermilchpulver sirup zwiebel knoblauch tomaten zutaten
  agua azucar harina aceite leche mantequilla almidon jarabe levadura acido aromas girasol tomate cebolla ajo especias huevo ingredientes
  acqua zucchero farina frumento olio latte burro uova amido sciroppo lievito aromi girasole pomodoro cipolla aglio spezie sale ingredienti
  suiker zout tarwebloem bloem olie melk boter zetmeel gist zuur specerijen zonnebloemolie palmolie raapolie ui knoflook ingredienten water
  su seker tuz un unu bugday yag yagi sut tereyagi yumurta nisasta surup maya asit baharat aycicek domates sogan sarimsak icindekiler
  air gula garam tepung terigu gandum minyak kelapa sawit susu mentega telur kanji pati ragi perisa rempah bawang jagung beras komposisi ramuan bahan
  ماء مياه سكر ملح دقيق قمح زيت نباتي حليب زبدة بيض نشا شراب حمض خميرة نكهة ملون مستحلب بهارات طماطم بصل ثوم ارز كاكاو مكونات المكونات
  پانی چینی نمک آٹا میدہ گندم تیل خوردنی دودھ مکھن انڈا انڈے نشاستہ خمیر مصالحے مرچ ٹماٹر پیاز لہسن چاول اجزاء سرکہ ہلدی زیرہ
`);

// Label words from other languages that could be mistaken for a covered one.
const FOREIGN = list(`
  acucar farinha oleo agua-de leite toucinho porco banha vinho ovos amido manteiga fermento corante aromatizante
  socker vetemjol flask svin salt-och vatten mjolk smor agg starkelse jast rapsolja solrosolja kryddor
  sukker hvedemel hvetemel svinekod svinekjott vand vann maelk melk-og flode aeg olje solsikkeolie krydderier
  sokeri vehnajauho sianliha suola vesi maito oljy maitojauhe kananmuna
  cukier maka pszenna sol woda mleko olej tluszcz wieprzowy wieprzowina zelatyna jaja skrobia drozdze
  cukr mouka psenicna sul voda mleko veprove sadlo zelatina vejce skrob drozdi cukor muka bravcove mast
  buzaliszt sertes serteszsir sertesgelatin viz tej tojas so etkezesi napraforgoolaj
  zahar faina grau sare apa lapte untura porc-de oua ulei drojdie amidon-de carne-de
  secer brasno svinjska svinjsko mlijeko mleko jaja kvasac sol-i sladkor moka svinjina
  baboy asukal asin tubig harina-ng mantika gatas
  duong muoi thit heo lon nuoc dau bot mi
  آرد شکر روغن خوک آب
`);
FOREIGN.delete("so"); FOREIGN.delete("mi"); FOREIGN.delete("lon"); FOREIGN.delete("sol"); FOREIGN.delete("bot"); FOREIGN.delete("آب");
for (const word of KNOWN) FOREIGN.delete(word);

export function isSupported(text) {
  if (!text) return true;
  const letters = letterCount(text);
  // Chinese, Japanese, Thai, Hindi, Russian, Greek and so on.
  const covered = (text.match(/\p{Script=Latin}|\p{Script=Arabic}/gu) ?? []).length;
  if (letters >= 4 && covered < letters * 0.8) return false;
  const clean = normalize(text);
  const words = clean.match(/\p{L}+/gu) ?? [];
  if (words.some((w) => FOREIGN.has(w))) return false;
  if (letters < 20) return true;
  const parts = clean.split(/[,،;:.()[\]]/).filter((p) => /\p{L}{2}/u.test(p));
  const known = parts.filter((p) => (p.match(/\p{L}+/gu) ?? []).some((w) => KNOWN.has(w) || KNOWN.has(w.replace(/^(?:وال|بال|ال|و|ب)/, ""))));
  return known.length >= Math.max(1, parts.length / 6);
}

// ---------- Misread words ----------

const RISKY = ["gelatine", "gelatin", "alcohol", "ethanol", "bacon", "porcine", "glycerine", "glycerin", "glycerol", "carmine", "cochineal", "shellac", "rennet", "collagen",
  "tallow", "diglycerides", "monoglycerides", "gelatina", "jelatin", "schwein", "schinken", "jambon", "chicken", "sausage", "brandy", "whisky", "liqueur",
  "خنزير", "جيلاتين", "خنزیر", "جیلاٹن"].map(normalize);

function oneEdit(a, b) {
  if (a === b || Math.abs(a.length - b.length) > 1) return false;
  let i = 0;
  while (i < a.length && a[i] === b[i]) i++;
  if (a.length === b.length) return a.slice(i + 1) === b.slice(i + 1);
  return a.length > b.length ? a.slice(i + 1) === b.slice(i) : a.slice(i) === b.slice(i + 1);
}

/** True when the camera may have misread a word that matters, such as "gelat1ne" or "bacan". */
export function hasNearMiss(text) {
  const words = normalize(text).match(/[\p{L}\p{N}]+/gu) ?? [];
  return words.some((w) => w.length >= 5 && !KNOWN.has(w) && RISKY.some((r) => oneEdit(w, r)))
    || words.some((w) => /^(?:p[o0]r[ck]|[1il]ard|w[1i]ne|h[a4]m|r[u]m|b[e3]{2}r|b[e3]{2}f)$/.test(w) && /\d/.test(w));
}

// "Halal Hai? The Game": example foods to sort into halal, doubtful and haram.
// The answers aren't written here. They come from the same rules as the scanner, so the two can never disagree.
// Foods that depend on a question a scholar is still reviewing, such as prawns or wine vinegar, are left out.
import { analyze } from "./engine.js";

/** English first, because that is what the rules check. Then Arabic, Urdu and French. */
const INGREDIENTS = {
  sugar: ["Sugar", "سكر", "چینی", "Sucre"], salt: ["Salt", "ملح", "نمک", "Sel"], water: ["Water", "ماء", "پانی", "Eau"],
  flour: ["Wheat flour", "دقيق القمح", "گندم کا آٹا", "Farine de blé"], milk: ["Milk", "حليب", "دودھ", "Lait"], rice: ["Rice", "أرز", "چاول", "Riz"],
  oil: ["Vegetable oil", "زيت نباتي", "سبزیوں کا تیل", "Huile végétale"], olive: ["Olive oil", "زيت الزيتون", "زیتون کا تیل", "Huile d’olive"],
  tomato: ["Tomatoes", "طماطم", "ٹماٹر", "Tomates"], potato: ["Potatoes", "بطاطس", "آلو", "Pommes de terre"], oats: ["Oats", "شوفان", "جئی", "Flocons d’avoine"],
  honey: ["Honey", "عسل", "شہد", "Miel"], dates: ["Dates", "تمر", "کھجور", "Dattes"], cocoa: ["Cocoa", "كاكاو", "کوکو", "Cacao"], butter: ["Butter", "زبدة", "مکھن", "Beurre"],
  lemon: ["Lemon juice", "عصير الليمون", "لیموں کا رس", "Jus de citron"], juice: ["Fruit juice", "عصير فواكه", "پھلوں کا رس", "Jus de fruits"], mango: ["Mango", "مانجو", "آم", "Mangue"],
  yeast: ["Yeast", "خميرة", "خمیر", "Levure"], chickpeas: ["Chickpeas", "حمص", "چنے", "Pois chiches"], tahini: ["Tahini", "طحينة", "تل کا پیسٹ", "Tahini"],
  lentils: ["Lentils", "عدس", "دال", "Lentilles"], spices: ["Spices", "توابل", "مسالے", "Épices"], corn: ["Corn", "ذرة", "مکئی", "Maïs"], eggs: ["Eggs", "بيض", "انڈے", "Œufs"],
  peanuts: ["Peanuts", "فول سوداني", "مونگ پھلی", "Cacahuètes"], halalChicken: ["Halal chicken", "دجاج حلال", "حلال مرغی", "Poulet halal"], fish: ["Fish", "سمك", "مچھلی", "Poisson"],
  gelatine: ["Gelatine", "جيلاتين", "جیلاٹن", "Gélatine"], e471: ["Emulsifier (E471)", "مستحلب (E471)", "ایملسیفائر (E471)", "Émulsifiant (E471)"], e120: ["Carmine (E120)", "كارمين (E120)", "کارمین (E120)", "Carmin (E120)"],
  e904: ["Shellac (E904)", "شيلاك (E904)", "شیلاک (E904)", "Gomme-laque (E904)"], e920: ["L-cysteine (E920)", "سيستين (E920)", "ایل سسٹین (E920)", "L-cystéine (E920)"], e422: ["Glycerine (E422)", "جلسرين (E422)", "گلیسرین (E422)", "Glycérine (E422)"],
  vanilla: ["Vanilla extract", "خلاصة الفانيليا", "ونیلا ایکسٹریکٹ", "Extrait de vanille"], beef: ["Beef", "لحم بقر", "گائے کا گوشت", "Bœuf"], chicken: ["Chicken", "دجاج", "مرغی", "Poulet"],
  fat: ["Animal fat", "دهن حيواني", "حیوانی چربی", "Graisse animale"], rennet: ["Rennet", "منفحة", "رینٹ", "Présure"],
  pork: ["Pork", "لحم خنزير", "خنزیر کا گوشت", "Porc"], ham: ["Ham (pork)", "لحم خنزير مدخن", "ہیم (خنزیر کا گوشت)", "Jambon (porc)"], bacon: ["Bacon (pork)", "بيكون (خنزير)", "بیکن (خنزیر کا گوشت)", "Bacon (porc)"],
  pepperoni: ["Pepperoni (pork)", "ببروني (خنزير)", "پیپرونی (خنزیر کا گوشت)", "Pepperoni (porc)"], lard: ["Lard", "شحم الخنزير", "خنزیر کی چربی", "Saindoux"], porkGelatine: ["Pork gelatine", "جيلاتين خنزير", "خنزیر کی جیلاٹن", "Gélatine de porc"],
  wine: ["Wine", "نبيذ", "شراب (وائن)", "Vin"], beer: ["Beer", "بيرة", "بیئر", "Bière"], rum: ["Rum", "مشروب الروم الكحولي", "رم (شراب)", "Rhum"], blood: ["Blood", "دم", "خون", "Sang"],
};

const FOODS = [
  ["🧆", ["Hummus", "حمص بالطحينة", "حمص", "Houmous"], "chickpeas tahini olive lemon"],
  ["🌴", ["Stuffed dates", "تمر محشو", "بھری ہوئی کھجوریں", "Dattes fourrées"], "dates peanuts honey"],
  ["🥣", ["Porridge", "عصيدة الشوفان", "دلیہ", "Porridge"], "oats milk honey"],
  ["🥔", ["Potato chips", "رقائق البطاطس", "آلو کے چپس", "Chips"], "potato oil salt"],
  ["🥭", ["Mango lassi", "لاسي المانجو", "مینگو لسی", "Lassi à la mangue"], "mango milk sugar"],
  ["🫓", ["Flatbread", "خبز", "نان", "Pain plat"], "flour water yeast salt"],
  ["🍲", ["Lentil soup", "شوربة العدس", "دال", "Soupe de lentilles"], "lentils water spices salt"],
  ["🍚", ["Rice pudding", "أرز بالحليب", "کھیر", "Riz au lait"], "rice milk sugar"],
  ["🍿", ["Popcorn", "فشار", "پاپ کارن", "Pop-corn"], "corn oil salt"],
  ["🍋", ["Lemonade", "عصير ليمون", "لیموں پانی", "Citronnade"], "water lemon sugar"],
  ["🍗", ["Halal chicken nuggets", "ناجتس دجاج حلال", "حلال چکن نگٹس", "Nuggets de poulet halal"], "halalChicken flour oil salt"],
  ["🍳", ["Omelette", "عجة البيض", "آملیٹ", "Omelette"], "eggs butter salt"],
  ["🥜", ["Peanut butter", "زبدة الفول السوداني", "مونگ پھلی کا مکھن", "Beurre de cacahuète"], "peanuts salt"],
  ["🍬", ["Gummy lollies", "حلوى هلامية", "جیلی والی ٹافیاں", "Bonbons gélifiés"], "sugar gelatine juice"],
  ["☁️", ["Marshmallows", "مارشميلو", "مارش میلو", "Guimauves"], "sugar water gelatine"],
  ["🍨", ["Ice cream", "آيس كريم", "آئس کریم", "Crème glacée"], "milk sugar e471"],
  ["🍭", ["Red lollipop", "مصاصة حمراء", "سرخ لالی پاپ", "Sucette rouge"], "sugar water e120"],
  ["🍞", ["Sliced bread", "خبز مقطع", "ڈبل روٹی", "Pain de mie"], "flour water yeast e920"],
  ["🥧", ["Beef pie", "فطيرة لحم البقر", "بیف پائی", "Tourte au bœuf"], "flour beef salt"],
  ["🍜", ["Chicken noodles", "نودلز بالدجاج", "چکن نوڈلز", "Nouilles au poulet"], "flour chicken spices salt"],
  ["🍪", ["Vanilla biscuits", "بسكويت بالفانيليا", "ونیلا بسکٹ", "Biscuits à la vanille"], "flour butter sugar vanilla"],
  ["🍫", ["Shiny chocolates", "شوكولاتة لامعة", "چمکدار چاکلیٹ", "Chocolats brillants"], "cocoa sugar milk e904"],
  ["🧀", ["Cheese", "جبن", "پنیر", "Fromage"], "milk rennet salt"],
  ["🍟", ["Hot chips", "بطاطس مقلية", "فرنچ فرائز", "Frites"], "potato fat salt"],
  ["🍰", ["Soft cake", "كعكة طرية", "نرم کیک", "Gâteau moelleux"], "flour eggs sugar e422"],
  ["🍕", ["Pepperoni pizza", "بيتزا ببروني", "پیپرونی پیزا", "Pizza au pepperoni"], "flour tomato pepperoni"],
  ["🥓", ["Breakfast roll", "ساندويتش الفطور", "ناشتے کا رول", "Petit pain du matin"], "flour eggs bacon"],
  ["🥪", ["Lunch sandwich", "ساندويتش الغداء", "لنچ سینڈوچ", "Sandwich du midi"], "flour butter ham"],
  ["🥐", ["Flaky pastry", "معجنات هشة", "خستہ پیسٹری", "Pâte feuilletée"], "flour water lard salt"],
  ["🍝", ["Pasta sauce", "صلصة المعكرونة", "پاستا ساس", "Sauce pour pâtes"], "tomato olive wine salt"],
  ["🍮", ["Coffee dessert", "حلوى القهوة", "کافی میٹھا", "Dessert au café"], "milk cocoa sugar rum"],
  ["🐟", ["Battered fish", "سمك مقلي بالعجين", "تلی ہوئی مچھلی", "Poisson en beignet"], "fish flour beer oil"],
  ["🍧", ["Fruit jelly", "جيلي الفواكه", "فروٹ جیلی", "Gelée de fruits"], "juice sugar porkGelatine"],
  ["🌭", ["Hot dog", "نقانق", "ہاٹ ڈاگ", "Hot-dog"], "flour pork spices salt"],
  ["🍖", ["Black pudding", "نقانق الدم", "خون کا ساسیج", "Boudin noir"], "oats blood salt"],
];

const row = ([en, ar, ur, fr]) => ({ en, ar, ur, fr });
const ask = (text) => analyze({ source: "typed", ingredients: text, readable: true, languageSupported: true });

export const QUESTIONS = FOODS.map(([picture, name, list]) => {
  const names = list.split(" ").map((key) => INGREDIENTS[key]);
  return {
    picture, name: row(name), ingredients: names.map(row), answer: ask(names.map((n) => n[0]).join(", ")).status,
    /** The ingredients that decide it, each with the scanner's own reason. */
    why: names.flatMap((n) => ask(n[0]).findings.filter((f) => f.level !== "note").slice(0, 1).map((f) => ({ name: row(n), level: f.level, reasonKey: f.reasonKey }))),
  };
});

export const ROUND = 10;
const shuffle = (list) => {
  const a = [...list];
  for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; }
  return a;
};
/** Ten foods with a fair mix of answers. Foods from the last round are used only if there aren't enough others. */
export function newRound(last = []) {
  const pick = (answer, n) => shuffle(QUESTIONS.filter((q) => q.answer === answer)).sort((a, b) => last.includes(a) - last.includes(b)).slice(0, n);
  return shuffle([...pick("halal", 4), ...pick("doubtful", 3), ...pick("haram", 3)]);
}

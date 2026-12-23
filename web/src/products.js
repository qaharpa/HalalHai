// Product details from Open Food Facts.
import { analyze } from "./engine.js";
import { COVERED, isSupported } from "./language.js";
import { region } from "./i18n.js";

const HOST = "https://world.openfoodfacts.org";
const FIELDS = "code,lang,product_name,product_name_en,brands,image_front_small_url,ingredients_text,ingredients_text_en,categories_tags,labels_tags,additives_tags,allergens_tags,traces_tags,countries_tags";

export class LookupError extends Error {
  constructor(key) { super(key); this.key = key; }
}

async function get(path, params) {
  const url = new URL(path, HOST);
  // Browsers can't set a User-Agent, so the app names itself this way instead.
  for (const [k, v] of Object.entries({ ...params, fields: FIELDS, app_name: "HalalHai-Web", app_version: "1.0" })) url.searchParams.set(k, v);
  const abort = new AbortController();
  const timer = setTimeout(() => abort.abort(), 15000);
  try {
    const response = await fetch(url, { signal: abort.signal, credentials: "omit" });
    if (response.status === 404) throw new LookupError("error.notFound");
    if (!response.ok) throw new LookupError("error.server");
    return await response.json();
  } catch (error) {
    if (error instanceof LookupError) throw error;
    throw new LookupError(navigator.onLine ? "error.server" : "error.offline");
  } finally {
    clearTimeout(timer);
  }
}

const first = (...values) => values.map((v) => (typeof v === "string" ? v.trim() : "")).find(Boolean) ?? null;
const tags = (v) => (Array.isArray(v) ? v.filter((x) => typeof x === "string") : []);
export const safeImage = (url) => (/^https:\/\/[a-z0-9.-]+\.openfoodfacts\.org\//.test(url ?? "") ? url : null);

export function toInput(product, code) {
  const english = first(product.ingredients_text_en);
  const ingredients = english ?? first(product.ingredients_text);
  return {
    source: "barcode", code,
    productName: first(product.product_name_en, product.product_name),
    brand: first(product.brands),
    imageURL: safeImage(product.image_front_small_url),
    ingredients,
    categories: tags(product.categories_tags), additives: tags(product.additives_tags),
    allergens: tags(product.allergens_tags), traces: tags(product.traces_tags),
    certifiedHalal: tags(product.labels_tags).includes("en:halal"),
    readable: true,
    languageSupported: english || !product.lang || COVERED.has(product.lang) ? isSupported(ingredients) : false,
  };
}

export async function lookUp(code) {
  const reply = await get(`/api/v2/product/${code}.json`, {});
  if (!reply.product) throw new LookupError("error.notFound");
  return toInput(reply.product, code);
}

const country = () => {
  if (!region) return null;
  try { return "en:" + new Intl.DisplayNames(["en"], { type: "region" }).of(region).toLowerCase().replaceAll(" ", "-"); } catch { return null; }
};

/** Halal-certified products in the same category, closest match first. Stops after three searches, because the database limits them. */
export async function findAlternatives(input) {
  const here = country();
  for (const category of [...input.categories].reverse().slice(0, 3)) {
    const reply = await get("/api/v2/search", { categories_tags: category, labels_tags: "en:halal", page_size: "50" });
    const found = (reply.products ?? []).flatMap((product) => {
      const code = String(product.code ?? "");
      if (!/^\d+$/.test(code) || code === input.code) return [];
      const details = toInput(product, code);
      // A halal label alone isn't enough: skip anything our own rules flag as haram.
      if (!details.productName || analyze(details).status !== "halal") return [];
      return [{ name: details.productName, brand: details.brand, imageURL: details.imageURL, page: `${HOST}/product/${code}`,
        isLocal: here !== null && tags(product.countries_tags).includes(here) }];
    });
    if (found.length) return [...found.filter((p) => p.isLocal), ...found.filter((p) => !p.isLocal)].slice(0, 10);
  }
  return [];
}

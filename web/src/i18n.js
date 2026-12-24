import shared from "../../HalalLens/Resources/Strings.json";
import web from "./strings-web.json";
import { settings } from "./store.js";

const TABLE = { ...shared, ...web };
export const LANGUAGES = { en: "English", ar: "العربية", ur: "اردو", fr: "Français" };
export const isRTL = () => settings.language === "ar" || settings.language === "ur";
export const t = (key) => TABLE[key]?.[settings.language] ?? TABLE[key]?.en ?? key;

export const region = (() => {
  try { return new Intl.Locale(navigator.language).region ?? null; } catch { return null; }
})();
/** The chosen language with the person's own region, so dates follow local habits. */
const locale = () => `${settings.language}${region ? "-" + region : ""}-u-nu-latn`;
export const formatDate = (ms) => new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short", hour: "numeric", minute: "2-digit" }).format(ms);
export const formatNumber = (n) => new Intl.NumberFormat(locale()).format(n);
export const formatList = (items) => new Intl.ListFormat(locale(), { type: "conjunction" }).format(items);
export const languageName = (code) => new Intl.DisplayNames([settings.language], { type: "language" }).of(code);

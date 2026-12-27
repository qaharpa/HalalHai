// The halal checks. This follows HalalLens/Core in the iPhone app step for step,
// and web/test compares the two. Change the rules there, then run web/tools/export-rules.sh.
import data from "./rules.json";

// ICU allows escapes that JavaScript's Unicode mode rejects, such as \' and \-.
const compile = (source) => new RegExp(source.replace(/\\([^A-Za-z0-9^$\\.*+?()[\]{}|/])/gu, (m, c, at) => {
  const open = source.lastIndexOf("[", at), close = source.lastIndexOf("]", at);
  return c === "-" && open > close ? m : c;
}), "gu");

const P = Object.fromEntries(Object.entries(data.patterns).map(([k, v]) => [k, compile(v)]));
const RULES = data.rules.map((r) => ({ ...r, terms: compile(r.terms), exceptions: r.exceptions && compile(r.exceptions) }));
const DIET = Object.fromEntries(Object.entries(data.diet).map(([k, r]) => [k, {
  tags: r.tags, terms: r.terms && compile(r.terms), exceptions: r.exceptions && compile(r.exceptions),
}]));
export const NEEDS = data.needs;
const RANK = { note: 0, doubtful: 1, haram: 2 };

// ---------- Text ----------

const LETTERS = [["ı", "i"], ["’", "'"], ["‘", "'"], ["œ", "oe"], ["ß", "ss"], ["ـ", ""], ["ی", "ي"], ["ى", "ي"], ["ک", "ك"], ["ہ", "ه"], ["ھ", "ه"],
  ["ة", "ه"], ["ۃ", "ه"], ["أ", "ا"], ["إ", "ا"], ["آ", "ا"], ["ے", "ي"]];

/** Open Food Facts marks allergens with underscores: "_Soy_ protein". People shouldn't see them, and the rules shouldn't trip on them. */
export const withoutMarks = (text) => text.replace(/(?<=[\p{L}\p{N}])_+(?=[\p{L}\p{N}])/gu, " ").replaceAll("_", "");

export function normalize(text) {
  let s = withoutMarks(text).replace(/-\s*\n\s*/g, "").toLowerCase().normalize("NFC");
  for (const [from, to] of LETTERS) s = s.replaceAll(from, to);
  return s.normalize("NFD").replace(/\p{M}/gu, "").replace(/\s+/g, " ");
}

export const ranges = (regex, text) => [...text.matchAll(regex)].map((m) => [m.index, m.index + m[0].length]);
export const mask = (regex, text) => (regex ? text.replace(regex, (m) => "_".repeat(m.length)) : text);
const overlaps = (list, [a, b]) => list.some(([c, d]) => Math.max(a, c) < Math.min(b, d));
const count = (text, regex) => (text.match(regex) ?? []).length;
export const letterCount = (text) => count(text, /\p{L}/gu);

export function isNegated([start, end], text) {
  const before = text.slice(Math.max(0, start - 28), start);
  if (/(?:^|[^\p{L}])(?:no|non|not|without|free from|free of|0%|zero|sans|sans d'|pas de|ohne|sin|senza|zonder|tanpa|does not contain|contains no|contains no added|no added|خالي من|بدون|بغير)[\s-]*$/u.test(before)) return true;
  return /^(?:[\s-]+free(?!\p{L})|frei(?!\p{L})|[\s-]+frei(?!\p{L}))/u.test(text.slice(end, end + 8));
}

/** Is this an ingredient list, rather than the front of a pack? */
export function looksLikeIngredients(raw) {
  const text = normalize(raw);
  const header = ranges(P.header, text)[0];
  if (header) return letterCount(text.slice(header[1])) >= 4;
  return text.split(/[,،;]/).filter((part) => /\p{L}/u.test(part)).length >= 4;
}

// ---------- Findings ----------

function scanAdditives(text) {
  const found = [];
  const add = (number) => {
    const n = Number(number), hit = data.additives[n];
    if (hit) found.push({ level: hit[0], term: `E${n}`, reasonKey: hit[1] });
  };
  for (const m of text.matchAll(P.coded)) add(m[1]);
  for (const m of text.matchAll(P.classGroup)) for (const n of m[1].matchAll(P.bare)) add(n[1]);
  return found;
}

function scan(raw) {
  const text = normalize(raw);
  if (!text) return [];
  const traces = ranges(P.trace, text);
  const found = [];
  for (const rule of RULES) {
    for (const range of ranges(rule.terms, mask(rule.exceptions, text))) {
      if (isNegated(range, text)) continue;
      if (rule.level === "doubtful" && /(?<!non )(?<!non-)(?<!not )(?:halal|helal)(?: certified)?[\s-]*$/u.test(text.slice(Math.max(0, range[0] - 18), range[0]))) continue;
      const term = text.slice(...range);
      if (rule.level === "haram" && overlaps(traces, range)) found.push({ level: "doubtful", term, reasonKey: "reason.traces" });
      else found.push({ level: rule.level, term, reasonKey: rule.reasonKey });
    }
  }
  return found.concat(scanAdditives(text));
}

export const saysNotHalal = (raw) => ranges(P.denial, normalize(raw)).length > 0;

export function claimsHalal(raw) {
  const text = mask(P.denial, normalize(raw));
  return ranges(P.claim, text).some((r) => !isNegated(r, text));
}

/** In ingredient text, only a short line of its own counts, such as a logo reading "HALAL CERTIFIED". */
export const lineClaimsHalal = (raw) => raw.split(/\r\n|[\n\r\u000b\u000c\u0085\u2028\u2029]/).some((line) =>
  line.split(" ").filter(Boolean).length <= 5 && !/[,،()[\]]/.test(line) && claimsHalal(mask(P.partial, normalize(line))));

const filled = (s) => (s && s.trim() ? s.trim() : null);

/** Works out the verdict. It never answers "halal" without evidence. */
export function analyze(input) {
  const ingredients = filled(input.ingredients);
  const other = [input.productName, input.packText].map(filled).filter(Boolean).join(" . ");

  let findings = scan(ingredients ?? "").concat(scan(other).filter((f) => f.level !== "note"),
    scanAdditives((input.additives ?? []).map((t) => t.replaceAll("en:", "")).join(", ")));
  for (const tag of input.categories ?? []) {
    const reasonKey = data.haramCategories[tag];
    if (reasonKey) findings.push({ level: "haram", term: tag.replaceAll("en:", "").replaceAll("-", " "), reasonKey });
  }
  const seen = new Set();
  findings = findings.sort((a, b) => RANK[b.level] - RANK[a.level]).filter((f) => {
    const id = `${f.reasonKey}|${f.term}`;
    return !seen.has(id) && seen.add(id);
  });

  const verdict = (status, summaryKey, list = findings) => ({ status, summaryKey, findings: list });
  const certified = input.certifiedHalal || claimsHalal(other) || lineClaimsHalal(ingredients ?? "");

  // 1. Clear haram ingredients win over everything, including a halal claim.
  if (findings.some((f) => f.level === "haram")) return verdict("haram", certified ? "summary.conflict" : "summary.haram");
  if (saysNotHalal(`${other} . ${ingredients ?? ""}`)) return verdict("haram", "summary.notHalal");
  // 2. A halal certification settles doubtful sources.
  if (certified) return verdict("halal", input.certifiedHalal ? "summary.certified" : "summary.claim", findings.map((f) => ({ ...f, level: "note" })));
  if (findings.some((f) => f.level === "doubtful")) return verdict("doubtful", "summary.doubtful");
  // 3. Nothing was flagged. That only means something if the full list could be read.
  if (ingredients) {
    if (input.readable === false) return verdict("unknown", "summary.unreadable");
    if (input.languageSupported === false) return verdict("unknown", "summary.language");
    return verdict("halal", "summary.clean");
  }
  return verdict("unknown", input.source === "barcode" ? "summary.noIngredients" : "summary.unknown");
}

// ---------- Allergy and diet alerts ----------

const ANIMAL = new Set(["reason.pork", "reason.meat", "reason.gelatine", "reason.animalFat", "reason.blood", "reason.carmine", "reason.forbiddenAnimal", "reason.bone"]);

/** Reports what was found. An empty result means "nothing found", never "safe". */
export function dietAlerts(input, needs) {
  const text = normalize([input.ingredients, input.productName, input.packText].filter((x) => x != null).join(" . "));
  const traces = ranges(P.trace, text);
  const animal = scan(text).find((f) => ANIMAL.has(f.reasonKey));
  const check = (need) => {
    const rule = DIET[need];
    if (rule.tags.some((t) => input.allergens?.includes(t))) return { term: "", isTrace: false };
    let trace = null;
    if (rule.terms) {
      for (const range of ranges(rule.terms, mask(rule.exceptions, text))) {
        if (isNegated(range, text)) continue;
        const term = text.slice(...range);
        if (!overlaps(traces, range)) return { term, isTrace: false };
        trace ??= term;
      }
    }
    if (need === "vegetarian" || need === "vegan") return animal ? { term: animal.term, isTrace: false } : null;
    if (rule.tags.some((t) => input.traces?.includes(t))) return { term: "", isTrace: true };
    return trace === null ? null : { term: trace, isTrace: true };
  };
  return NEEDS.filter((n) => needs.includes(n)).flatMap((need) => {
    const hit = check(need);
    return hit ? [{ need, ...hit }] : [];
  });
}

// ---------- Barcodes ----------

export function isProductNumber(text) {
  if (!/^(?:\d{8}|\d{12,14})$/.test(text)) return false;
  const digits = [...text].map(Number), last = digits.pop();
  const sum = digits.reverse().reduce((total, d, i) => total + d * (i % 2 ? 1 : 3), 0);
  return (10 - (sum % 10)) % 10 === last;
}

/** Small American packs use a shortened 8-digit code. This restores the full 12 digits. */
function expandUPCE(text) {
  if (!/^[01]\d{7}$/.test(text)) return null;
  const d = [...text];
  const middle = "012".includes(d[6]) ? d[1] + d[2] + d[6] + "0000" + d[3] + d[4] + d[5]
    : d[6] === "3" ? d[1] + d[2] + d[3] + "00000" + d[4] + d[5]
    : d[6] === "4" ? d[1] + d[2] + d[3] + d[4] + "00000" + d[5]
    : d.slice(1, 6).join("") + "0000" + d[6];
  const full = d[0] + middle + d[7];
  return isProductNumber(full) ? full : null;
}

/** Works out what a scanned code holds: { product }, { website } or {}. */
export function parseCode(payload) {
  const text = payload.trim();
  if (isProductNumber(text)) return { product: text };
  const long = expandUPCE(text);
  if (long) return { product: long };
  for (const pattern of [/\/01\/(\d{8,14})(?:[/?#]|$)/, /^\(01\)(\d{14})/, /^\u001d?01(\d{14})/]) {
    const gtin = text.match(pattern)?.[1];
    if (gtin && isProductNumber(gtin)) return { product: gtin.length === 14 && gtin.startsWith("0") ? gtin.slice(1) : gtin };
  }
  try {
    const url = new URL(text);
    if (/^https?:$/.test(url.protocol)) return { website: url.href };
  } catch { /* Not a web address. */ }
  return {};
}

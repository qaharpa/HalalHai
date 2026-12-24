// Settings and history, kept in this browser only.
import { NEEDS } from "./engine.js";

const read = (key) => { try { return JSON.parse(localStorage.getItem(key)); } catch { return null; } };
const write = (key, value) => { try { localStorage.setItem(key, JSON.stringify(value)); return true; } catch { return false; } };
export const newId = () => `${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 8)}`;

const saved = read("halalhai.settings") ?? {};
const preferred = navigator.languages?.map((l) => l.slice(0, 2)).find((l) => ["en", "ar", "ur", "fr"].includes(l));

export const THEMES = ["blue", "teal", "violet", "rose", "coffee", "charcoal"];
export const MODES = ["auto", "light", "dark"];

export const settings = {
  language: ["en", "ar", "ur", "fr"].includes(saved.language) ? saved.language : preferred ?? "en",
  theme: THEMES.includes(saved.theme) ? saved.theme : "blue",
  mode: MODES.includes(saved.mode) ? saved.mode : "auto",
  /** Read on labels as well as English. Null means "same as the app". */
  labelLanguage: saved.labelLanguage ?? null,
  /** There is always at least one profile. An empty name is shown as "Me". */
  profiles: (Array.isArray(saved.profiles) && saved.profiles.length ? saved.profiles : [{ id: newId(), name: "", needs: [] }])
    .map((p) => ({ id: p.id, name: String(p.name ?? ""), needs: (p.needs ?? []).filter((n) => NEEDS.includes(n)) })),
};
export const saveSettings = () => write("halalhai.settings", settings);

/** The best score in the game, kept on this device. */
export const best = { get: () => Math.min(10, Number(read("halalhai.best")) || 0), set: (n) => write("halalhai.best", n) };

const LIMIT = 300;
let records = read("halalhai.history");
if (!Array.isArray(records)) records = [];

function save() {
  // If the browser is out of space, let go of the oldest scans that aren't favourites.
  while (!write("halalhai.history", records)) {
    const oldest = records.findLastIndex((r) => !r.isFavourite);
    if (oldest < 1) return;
    records.splice(oldest, 1);
  }
}

export const history = {
  all: () => records,
  get: (id) => records.find((r) => r.id === id),
  /** Scanning the same barcode again moves it to the top and keeps it a favourite. */
  add(input) {
    const record = { id: newId(), date: Date.now(), isFavourite: false, input };
    const old = input.code ? records.findIndex((r) => r.input.code === input.code) : -1;
    if (old >= 0) record.isFavourite = records.splice(old, 1)[0].isFavourite;
    records.unshift(record);
    while (records.length > LIMIT) {
      const oldest = records.findLastIndex((r) => !r.isFavourite);
      if (oldest < 1) break;
      records.splice(oldest, 1);
    }
    save();
    return record;
  },
  update(id, change) { const r = this.get(id); if (r) { change(r); save(); } },
  delete(id) { records = records.filter((r) => r.id !== id); save(); },
  clear() { records = records.filter((r) => r.isFavourite); save(); },
};

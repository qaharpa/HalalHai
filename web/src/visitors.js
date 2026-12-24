// Counts visitors with GoatCounter, without cookies. Nothing about scans is sent.
import config from "./config.json";

const code = String(config.counterCode ?? "").trim().toLowerCase();
export const countsVisitors = /^[a-z0-9][a-z0-9-]{0,49}$/.test(code);
const HOST = `https://${code}.goatcounter.com`;
const PERSON = "new-person", FLAG = "halalhai.counted";

async function record(params) {
  try {
    const response = await fetch(`${HOST}/count?${new URLSearchParams({ ...params, rnd: Math.random().toString(36).slice(2) })}`, { credentials: "omit", cache: "no-store", keepalive: true });
    return response.ok;
  } catch {
    return false; // Offline, or blocked by an ad blocker. Counting must never get in the way.
  }
}

/** Records this visit, and the first visit from each browser as a new person. */
export async function countVisit() {
  if (!countsVisitors || navigator.webdriver) return;
  record({ p: "/", t: "Halal Hai?" });
  try {
    // If the browser can't remember, don't count: every visit would look like a new person.
    if (localStorage.getItem(FLAG)) return;
    localStorage.setItem(FLAG, "pending");
    if (await record({ p: PERSON, t: "New person", e: "true" })) localStorage.setItem(FLAG, "yes");
    else localStorage.removeItem(FLAG);
  } catch { /* Private browsing can refuse storage. */ }
}

let total = null;
/** How many people have used the app, or null if that isn't known. */
export function peopleCount() {
  if (!countsVisitors) return Promise.resolve(null);
  total ??= (async () => {
    try {
      const response = await fetch(`${HOST}/counter/${PERSON}.json`, { credentials: "omit" });
      if (!response.ok) throw new Error("unavailable");
      // The number arrives as text with separators, such as "1 234".
      return Number(String((await response.json()).count).replace(/\D/g, "")) || null;
    } catch {
      total = null; // Try again next time.
      return null;
    }
  })();
  return total;
}

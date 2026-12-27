import { analyze, dietAlerts, parseCode, looksLikeIngredients, letterCount, NEEDS, withoutMarks } from "./engine.js";
import { analyzeBeauty, looksLikeBeauty } from "./beauty.js";
import { settings, saveSettings, THEMES, MODES, history, newId, best } from "./store.js";
import { t, isRTL, LANGUAGES, formatDate, formatNumber, formatList, languageName } from "./i18n.js";
import { isSupported, hasNearMiss } from "./language.js";
import { lookUp, findAlternatives, LookupError, safeImage } from "./products.js";
import { readCodes, readText, toCanvas, pixels, LABEL_LANGUAGES } from "./reader.js";
import { newRound, ROUND } from "./game.js";
import { canSendFeedback, sendFeedback } from "./feedback.js";
import { countVisit, countsVisitors, peopleCount } from "./visitors.js";
import { h, icon, seal, logo, shutterStar } from "./ui.js";

const screen = document.getElementById("screen");
const tabs = document.getElementById("tabs");
const TABS = ["scan", "nearby", "history", "settings"];
// Every opening starts on the welcome screen, except when the app reloads itself to update.
let tab = "welcome";
try { if (sessionStorage.getItem("halalhai.updating")) { sessionStorage.removeItem("halalhai.updating"); tab = "scan"; } } catch { /* Storage can be turned off. */ }

/** Skin care has its own rules. Scans saved before it was added have no kind, and are food. */
const check = (input) => (input.kind === "beauty" ? analyzeBeauty(input) : analyze(input));

// ---------- Sheets and messages ----------

/** Opens a full-height sheet. `build` returns its contents and runs again when `redraw` is called. */
function openSheet(build, onClose) {
  const sheet = h("dialog", { className: "sheet" });
  const controls = { close: () => sheet.close(), redraw };
  function redraw() {
    const top = sheet.querySelector(".sheet-body")?.scrollTop ?? 0;
    sheet.replaceChildren(...build(controls));
    const body = sheet.querySelector(".sheet-body");
    if (body) body.scrollTop = top;
  }
  sheet.addEventListener("close", () => { sheet.remove(); onClose?.(); updateCamera(); });
  document.body.append(sheet);
  redraw();
  sheet.showModal();
  updateCamera();
  return controls;
}

const sheetBar = (title, start, end = []) => h("header", { className: "sheet-bar" }, h("div", {}, start), h("h2", {}, title), h("div", {}, end));

function showMessage(key, { titleKey = "error.title", website, action } = {}) {
  const dialog = h("dialog", { className: "message" },
    h("h2", {}, t(titleKey)), h("p", {}, t(key)),
    h("div", { className: "message-actions" },
      website && h("a", { className: "button quiet", href: website, target: "_blank", rel: "noopener noreferrer" }, t("qr.open")),
      action && h("button", { className: "button danger", onclick: () => { dialog.close(); action.run(); } }, t(action.key)),
      h("button", { className: "button", autofocus: true, onclick: () => dialog.close() }, t(action ? "common.cancel" : "common.ok"))));
  dialog.addEventListener("close", () => { dialog.remove(); lastSeen.at = Date.now(); updateCamera(); });
  document.body.append(dialog);
  dialog.showModal();
  updateCamera();
}

/** Typed text sets its own direction, but an empty box follows the page. */
const typed = { onkeyup: (e) => { if (e.target.value) e.target.dir = "auto"; else e.target.removeAttribute("dir"); } };

// ---------- Checking ----------

let job = 0;
const busy = { on: false };

/** Runs a check with the "Checking…" panel showing. Pressing Cancel ignores its result. */
async function run(work) {
  if (busy.on) return;
  const mine = ++job;
  setBusy(t("scan.checking"));
  let finish = null;
  try {
    finish = await work((text, note) => { if (mine === job) setBusy(text, note); });
  } catch (error) {
    finish = () => showMessage(error instanceof LookupError ? error.key : "error.reader");
  }
  if (mine !== job) return;
  setBusy(null);
  finish?.();
}

function setBusy(text, note) {
  busy.on = text !== null;
  const panel = document.getElementById("busy");
  panel.hidden = !busy.on;
  if (busy.on) {
    panel.replaceChildren(h("div", { className: "busy-card" }, h("div", { className: "spinner" }), h("p", {}, text), note && h("p", { className: "small" }, note),
      h("button", { className: "button quiet-on-dark", onclick: () => { job++; setBusy(null); lastSeen.at = Date.now(); updateCamera(); } }, t("common.cancel"))));
  }
  updateCamera();
}

const showNew = (input) => () => openResult(history.add(input).id, () => { lastSeen.at = Date.now(); });

async function checkCode(payload) {
  const code = parseCode(payload);
  if (code.product) {
    const input = await lookUp(code.product);
    return showNew(input);
  }
  return () => (code.website ? showMessage("qr.website", { website: code.website }) : showMessage("qr.unusable"));
}

/**
 * The pack in hand is the best evidence, so a readable ingredient list comes first,
 * then a barcode, then other words on the pack.
 */
async function checkPhoto(canvas, progress) {
  const codes = await readCodes(pixels(toCanvas(canvas, canvas.width, canvas.height, undefined, 2000)), true).catch(() => []);
  const parsed = codes.map(parseCode);
  const product = parsed.find((c) => c.product)?.product;
  const website = parsed.find((c) => c.website)?.website;

  progress(t("scan.reading"), t("scan.firstTime"));
  let label;
  try {
    label = await readText(canvas, settings.labelLanguage ?? settings.language, (m) => { if (m.status === "recognizing text") progress(t("scan.reading")); });
  } catch (error) {
    if (product) return checkCode(product);
    throw error;
  }

  if (looksLikeIngredients(label.text)) {
    let input = { source: "label", categories: [], additives: [], allergens: [], traces: [], certifiedHalal: false };
    // Use the database for the name and picture when the barcode is in the photo too.
    if (product) input = { ...(await lookUp(product).catch(() => input)), source: "label" };
    input.ingredients = label.text;
    input.readable = label.readable && !hasNearMiss(label.text);
    if (input.kind !== "beauty" && looksLikeBeauty(label.text)) input.kind = "beauty";
    input.languageSupported = isSupported(label.text);
    return showNew(input);
  }
  if (product) return checkCode(product);
  if (website) return () => showMessage("qr.website", { website });
  if (label.confidence < 50 || letterCount(label.text) < 3) return () => showMessage("error.photo");
  return showNew({ source: "photo", packText: label.text, categories: [], additives: [], allergens: [], traces: [], certifiedHalal: false });
}

async function openPhotoFile(file) {
  let bitmap;
  try { bitmap = await createImageBitmap(file); } catch { return showMessage("error.photo"); }
  const canvas = toCanvas(bitmap, bitmap.width, bitmap.height, undefined, 3000);
  bitmap.close();
  run((progress) => checkPhoto(canvas, progress));
}

// ---------- Camera ----------

const camera = { state: "off", stream: null, video: null };
const lastSeen = { payload: null, at: 0, repeats: 0 };

const cameraWanted = () => tab === "scan" && !document.hidden;
const scanning = () => cameraWanted() && camera.state === "ready" && !busy.on && !document.querySelector("dialog[open]");

async function startCamera() {
  if (camera.state === "starting" || camera.state === "ready") return;
  if (!navigator.mediaDevices?.getUserMedia) { camera.state = "unavailable"; return drawScan(); }
  camera.state = "starting";
  drawScan();
  try {
    const stream = await navigator.mediaDevices.getUserMedia({ audio: false, video: { facingMode: { ideal: "environment" }, width: { ideal: 2560 }, height: { ideal: 1440 } } });
    await tuneCamera(stream.getVideoTracks()[0]);
    if (!cameraWanted()) { stream.getTracks().forEach((track) => track.stop()); camera.state = "off"; return; }
    camera.stream = stream;
    camera.state = "ready";
    // Phones can take the camera away, for example during a call.
    stream.getVideoTracks()[0].addEventListener("ended", () => { stopCamera(); updateCamera(); });
  } catch (error) {
    camera.state = error.name === "NotAllowedError" ? "denied" : "unavailable";
  }
  drawScan();
}

function stopCamera() {
  camera.stream?.getTracks().forEach((track) => track.stop());
  camera.stream = null;
  if (camera.state === "ready") camera.state = "off";
}

/** Starts or stops the camera to suit what's on screen. */
function updateCamera() {
  if (!cameraWanted()) stopCamera();
  else if (camera.state === "off") startCamera();
}

/** The part of the camera picture the person can see, or just a band across its middle. */
function visibleFrame(longest, middle = 1) {
  const { video } = camera, box = video.getBoundingClientRect();
  const vw = video.videoWidth, vh = video.videoHeight;
  if (!vw || !box.width) return null;
  const scale = Math.max(box.width / vw, box.height / vh);
  const w = Math.min(vw, box.width / scale), height = Math.min(vh, box.height / scale) * middle;
  return toCanvas(video, vw, vh, [(vw - w) / 2, (vh - height) / 2, w, height], longest);
}

/**
 * Phones can't focus on something held very close. Zooming in means the pack can be held
 * further back, where it is sharp, and still fill the guide.
 */
async function tuneCamera(track) {
  const can = track.getCapabilities?.() ?? {};
  const wanted = [];
  if (can.focusMode?.includes("continuous")) wanted.push({ focusMode: "continuous" });
  if (can.zoom?.max >= 2 && can.zoom.min <= 1) wanted.push({ zoom: 2 });
  // One at a time, so a phone that refuses one still gets the other.
  for (const setting of wanted) await track.applyConstraints({ advanced: [setting] }).catch(() => {});
}

const watch = { closeUp: false, failures: 0 };

/** Looks for a barcode several times a second. Nothing needs to be pressed. */
async function scanLoop() {
  if (scanning() && camera.video?.readyState >= 2) {
    try {
      // Take turns: a quick look at the whole view, then a careful look at the guide in full detail.
      watch.closeUp = !watch.closeUp;
      const frame = watch.closeUp ? visibleFrame(1600, 0.55) : visibleFrame(1280);
      const [payload] = frame ? await readCodes(pixels(frame), watch.closeUp) : [];
      watch.failures = 0;
      if (payload && scanning()) {
        const justClosed = payload === lastSeen.payload && Date.now() - lastSeen.at < 4000;
        lastSeen.repeats = payload === lastSeen.payload ? lastSeen.repeats + 1 : 1;
        lastSeen.payload = payload;
        // Full-length product numbers and web links check themselves. Shorter codes must be read twice.
        const isCertain = /^\d{12,14}$/.test(payload) ? Boolean(parseCode(payload).product) : /^https?:/i.test(payload);
        if ((isCertain || lastSeen.repeats >= 2) && !justClosed) {
          lastSeen.repeats = 0;
          navigator.vibrate?.(40);
          run(() => checkCode(payload));
        }
      }
    } catch {
      // Say so if the barcode reader never loads, instead of looking as if it is still trying.
      if (++watch.failures === 20) showMessage("error.scanner");
    }
  }
  setTimeout(scanLoop, 90);
}

function takePhoto() {
  const frame = camera.state === "ready" ? visibleFrame(3000) : null;
  if (!frame) return showMessage("error.camera");
  run((progress) => checkPhoto(frame, progress));
}

// ---------- Welcome ----------

function drawWelcome() {
  screen.className = "welcome";
  screen.replaceChildren(
    h("div", { className: "welcome-body" },
      logo(),
      h("h1", {}, h("bdi", {}, t("app.name"))),
      h("p", {}, t("welcome.text")),
      h("button", { className: "button on-dark", onclick: () => { tab = "scan"; drawAll(); } }, t("welcome.scan")),
      h("button", { className: "button quiet-on-dark", onclick: openGame }, t("game.play"))),
    h("p", { className: "welcome-by" }, t("welcome.by")));
}

// ---------- Scan ----------

function drawScan() {
  if (tab !== "scan") return;
  const fileInput = h("input", { type: "file", accept: "image/*", hidden: true, onchange: (e) => { const [file] = e.target.files; e.target.value = ""; if (file) openPhotoFile(file); } });
  let view;
  if (camera.state === "ready") {
    camera.video = h("video", { muted: true, playsInline: true, autoplay: true, "aria-label": t("tab.scan") });
    camera.video.srcObject = camera.stream;
    camera.video.play().catch(() => {});
    view = [camera.video, h("div", { className: "guide" }), h("p", { className: "tip" }, t("scan.tip"))];
  } else if (camera.state === "starting" || camera.state === "off") {
    view = h("div", { className: "notice" }, h("div", { className: "spinner" }));
  } else {
    view = h("div", { className: "notice" }, h("p", {}, t(camera.state === "denied" ? "scan.denied" : "scan.noCamera")),
      h("button", { className: "button on-dark", onclick: () => { camera.state = "off"; startCamera(); } }, t("scan.retry")));
  }
  screen.className = "scan";
  screen.replaceChildren(
    h("h1", { className: "visually-hidden" }, t("app.name")),
    h("div", { className: "viewfinder" }, view),
    h("div", { className: "controls" },
      camera.state === "ready" && h("p", {}, t("scan.hint")),
      h("div", { className: "control-row" },
        h("button", { className: "side", onclick: () => fileInput.click() }, icon("photos"), h("span", {}, t("scan.upload"))),
        h("button", { className: "shutter", "aria-label": t("scan.takePhoto"), disabled: camera.state !== "ready", onclick: takePhoto }, shutterStar()),
        h("button", { className: "side", onclick: typeIngredients }, icon("keyboard"), h("span", {}, t("scan.type")))),
      fileInput));
}

function openEditor(text, onCheck) {
  openSheet(({ close }) => {
    const button = h("button", { className: "button wide", disabled: !text.trim(), onclick: () => { const value = area.value.trim(); close(); onCheck(value); } }, t("type.check"));
    const area = h("textarea", { value: text, rows: 10, placeholder: t("type.hint"), "aria-label": t("type.title"), ...typed, spellcheck: false, autofocus: true, oninput: () => { button.disabled = !area.value.trim(); } });
    return [sheetBar(t("type.title"), h("button", { className: "text-button", onclick: close }, t("common.cancel"))), h("div", { className: "sheet-body" }, area, button)];
  });
}

function typeIngredients() {
  openEditor("", (text) => showNew({ source: "typed", kind: looksLikeBeauty(text) ? "beauty" : "food", ingredients: text, readable: true, languageSupported: isSupported(text), categories: [], additives: [], allergens: [], traces: [], certifiedHalal: false })());
}

// ---------- Result ----------

const section = (title, ...rows) => h("section", {}, title && h("h3", {}, title), h("div", { className: "card" }, rows));
const picture = (url, className = "picture") => (safeImage(url) ? h("img", { className, src: url, alt: "", loading: "lazy", referrerPolicy: "no-referrer", onerror: (e) => e.target.remove() }) : null);
const capital = (s) => s.charAt(0).toUpperCase() + s.slice(1);
const profileName = (p) => p.name || t("family.me");

function openResult(id, onClose) {
  let search = { state: "idle" };
  openSheet(({ close, redraw }) => {
    const record = history.get(id);
    const { input } = record, verdict = check(input), isBeauty = input.kind === "beauty";
    const main = verdict.findings.filter((f) => f.level !== "note"), notes = verdict.findings.filter((f) => f.level === "note");
    const edit = () => openEditor(withoutMarks(input.ingredients ?? ""), (text) => {
      history.update(id, (r) => Object.assign(r.input, { ingredients: text, readable: true, checked: true, languageSupported: isSupported(text) }));
      redraw();
    });
    const finding = (f) => h("div", { className: "row top" }, h("span", { className: `dot dot-${f.level === "note" ? "unknown" : f.level}` }, icon(f.level === "note" ? "unknown" : f.level)),
      h("div", {}, h("strong", {}, h("bdi", {}, capital(f.term))), h("p", { className: "small" }, t(f.reasonKey))));

    async function share() {
      const text = [input.productName, `${t(`status.${verdict.status}`)}: ${t(verdict.summaryKey)}`, ...main.map((f) => `• ${f.term}: ${t(f.reasonKey)}`), t(isBeauty ? "beauty.unreviewed" : "result.unreviewed"), t("result.disclaimer")].filter(Boolean).join("\n");
      try {
        if (navigator.share) await navigator.share({ text });
        else { await navigator.clipboard.writeText(text); toast(t("result.copied")); }
      } catch { /* The person closed the share menu. */ }
    }

    async function searchAlternatives() {
      search = { state: "loading" };
      redraw();
      try { search = { state: "done", items: await findAlternatives(input) }; } catch (error) { search = { state: "failed", key: error.key === "error.offline" ? "error.offline" : "error.server" }; }
      if (document.querySelector("dialog.sheet[open]")) redraw();
    }
    const findButton = () => h("button", { className: "row link", onclick: searchAlternatives }, t("alt.find"));
    const alternatives = () => section(t("alt.title"),
      search.state === "idle" ? findButton()
        : search.state === "loading" ? h("div", { className: "row" }, h("div", { className: "spinner dark" }))
        : search.state === "failed" ? [h("p", { className: "row" }, t(search.key)), findButton()]
        : search.items.length === 0 ? h("p", { className: "row" }, t("alt.none"))
        : search.items.map((item) => h("a", { className: "row", href: item.page, target: "_blank", rel: "noopener noreferrer" }, picture(item.imageURL),
            h("div", {}, h("strong", {}, h("bdi", {}, item.name)), item.brand && h("p", { className: "small" }, h("bdi", {}, item.brand)), item.isLocal && h("p", { className: "small brand" }, t("alt.local"))))));

    const alerts = settings.profiles.filter((p) => p.needs.length).map((p) => {
      // Allergens have Latin names on cosmetics, so saying "none found" there would be unsafe.
      if (isBeauty) return null;
      const found = dietAlerts(input, p.needs);
      return section(settings.profiles.length > 1 ? profileName(p) : t("alerts.title"), found.length ? found.map((a) => {
        const isDiet = a.need === "vegetarian" || a.need === "vegan";
        const word = t(isDiet ? "alerts.notSuitable" : a.isTrace ? "alerts.traces" : "alerts.contains");
        return h("div", { className: "row top" }, h("span", { className: a.isTrace ? "tone-doubtful" : "tone-haram" }, icon("warning")),
          h("div", {}, h("strong", {}, t(`need.${a.need}`)), h("p", { className: "small" }, word, a.term && [": ", h("bdi", {}, a.term)])));
      }) : h("p", { className: "row" }, t(input.ingredients ? "alerts.none" : "alerts.noData")));
    });

    return [
      sheetBar(t("result.title"), h("button", { className: "text-button", onclick: close }, t("common.done")), [
        h("button", { className: "icon-button", "aria-label": t("result.share"), onclick: share }, icon("share")),
        h("button", { className: "icon-button", "aria-label": t(record.isFavourite ? "result.unfavourite" : "result.favourite"), "aria-pressed": String(record.isFavourite), onclick: () => { history.update(id, (r) => { r.isFavourite = !r.isFavourite; }); redraw(); } }, icon("heart", record.isFavourite)),
      ]),
      h("div", { className: "sheet-body" },
        h("div", { className: "verdict" }, seal(verdict.status, "large"), h("p", { className: `verdict-title tone-${verdict.status}` }, t(`status.${verdict.status}`)), h("p", {}, t(verdict.summaryKey)),
          input.source === "label" && !input.checked && verdict.status !== "haram" && h("p", { className: "small" }, t("result.checkWords"), " ", verdict.status === "halal" && t("result.wholeList"))),
        (input.productName || safeImage(input.imageURL)) && section(null, h("div", { className: "row" }, picture(input.imageURL, "picture big"), h("div", {}, h("strong", {}, h("bdi", {}, input.productName ?? input.code)), input.brand && h("p", { className: "small" }, h("bdi", {}, input.brand))))),
        isBeauty && settings.profiles.some((p) => p.needs.length) && section(t("alerts.title"), h("p", { className: "row" }, t("beauty.noAlerts"))),
        alerts,
        main.length > 0 && section(t("result.why"), main.map(finding)),
        notes.length > 0 && section(t("result.notes"), notes.map(finding)),
        !isBeauty && verdict.status !== "halal" && input.categories?.length > 0 && alternatives(),
        input.ingredients ? section(t("result.ingredients"), h("p", { className: "row label-text", dir: "auto" }, withoutMarks(input.ingredients)), h("button", { className: "row link", onclick: edit }, t("result.edit")))
          : [input.packText && section(t("result.packText"), h("p", { className: "row label-text", dir: "auto" }, input.packText)), section(null, h("button", { className: "row link", onclick: edit }, t("type.title")))],
        canSendFeedback && section(null, h("button", { className: "row link", onclick: () => openFeedback(record) }, t("feedback.wrong"))),
        // A label or typed list could be either, so the person can correct the app's guess.
        input.source !== "barcode" && h("div", { className: "kind" }, h("h3", {}, t("beauty.checkedAs")), segmented([["food", t("beauty.food")], ["beauty", t("beauty.beauty")]], isBeauty ? "beauty" : "food", (kind) => { history.update(id, (r) => { r.input.kind = kind; }); redraw(); })),
        h("p", { className: "footnote" }, h("strong", {}, t(isBeauty ? "beauty.unreviewed" : "result.unreviewed"))),
        h("p", { className: "footnote" }, t("result.disclaimer"))),
    ];
  }, () => { onClose?.(); if (tab === "history") drawHistory(); });
}

function toast(text) {
  const el = h("div", { className: "toast", role: "status", popover: "manual" }, text);
  document.body.append(el);
  el.showPopover?.();
  setTimeout(() => el.remove(), 2000);
}

// ---------- Nearby ----------

const nearby = { kind: "restaurants", place: "", state: "idle", here: null, suburb: null, suburbFor: null };

/** Finds where the person is, so the maps search around them and not in the middle of the nearest city. */
function locate() {
  if (nearby.state === "locating") return;
  if (!navigator.geolocation) { nearby.state = "failed"; return; }
  if (nearby.state !== "found") nearby.state = "locating";
  const done = (state, here) => { nearby.state = state; nearby.here = here; if (nearby.place.trim()) findSuburb(); if (tab === "nearby") nearby.refresh?.(); };
  navigator.geolocation.getCurrentPosition(
    ({ coords }) => done("found", `${coords.latitude.toFixed(4)},${coords.longitude.toFixed(4)}`),
    () => done("failed", null),
    { enableHighAccuracy: true, timeout: 12000, maximumAge: 60000 });
}

/**
 * The Google Maps app ignores the position in a link, so a search by name needs the suburb in words.
 * Only a rough position, to about a kilometre, is sent to look it up, and only once a name is typed.
 */
async function findSuburb() {
  const rough = nearby.here?.split(",").map((n) => Number(n).toFixed(2)).join(",");
  if (!rough || nearby.suburbFor === rough) return;
  nearby.suburbFor = rough;
  nearby.suburb = null;
  const [latitude, longitude] = rough.split(",");
  const abort = new AbortController();
  const timer = setTimeout(() => abort.abort(), 6000);
  try {
    const response = await fetch(`https://api.bigdatacloud.net/data/reverse-geocode-client?${new URLSearchParams({ latitude, longitude, localityLanguage: "en" })}`, { credentials: "omit", signal: abort.signal });
    if (!response.ok) throw new Error("unavailable");
    const place = await response.json();
    const name = [place.locality || place.city, place.principalSubdivision || place.countryName].filter(Boolean).join(", ");
    if (nearby.suburbFor === rough) nearby.suburb = name.slice(0, 120) || null;
  } catch {
    if (nearby.suburbFor === rough) nearby.suburbFor = null; // Search without it, and try again next time.
  } finally {
    clearTimeout(timer);
  }
  if (tab === "nearby") nearby.refresh?.();
}

function mapLinks() {
  const words = { restaurants: "halal restaurant", shops: "halal butcher" }[nearby.kind], place = nearby.place.trim();
  if (!place && !nearby.here) return null;
  // What's typed can be a place's name or a suburb, so it is added to the search as it is.
  const query = encodeURIComponent(!place ? words : nearby.suburb ? `${words} ${place} near ${nearby.suburb}` : `${words} ${place}`);
  if (!nearby.here) return { apple: `https://maps.apple.com/search?query=${query}`, google: `https://www.google.com/maps/search/?api=1&query=${query}` };
  // A wide screen fits the same area when zoomed in further, which spreads the pins out.
  const zoom = innerWidth > 800 ? 15 : 14;
  return { apple: `https://maps.apple.com/search?query=${query}&center=${nearby.here}&span=0.03,0.03`, google: `https://www.google.com/maps/search/${query}/@${nearby.here},${zoom}z` };
}

function drawNearby() {
  const link = (key, quiet) => h("a", { className: `button wide${quiet ? " quiet" : ""}`, target: "_blank", rel: "noopener noreferrer" }, t(key));
  const searchKey = nearby.kind === "shops" ? "near.searchShops" : "near.search";
  // Google Maps leads because Apple Maps left out nearby branches when this was tried on a real iPhone.
  const google = link("near.google"), apple = link("near.apple", true);
  const status = h("div", { className: "footnote", role: "status" });
  // Until there is somewhere to search, the buttons stay off rather than opening the wrong city.
  nearby.refresh = () => {
    const links = mapLinks();
    for (const [el, name] of [[apple, "apple"], [google, "google"]]) {
      if (links) { el.href = links[name]; el.removeAttribute("aria-disabled"); } else { el.removeAttribute("href"); el.setAttribute("aria-disabled", "true"); }
    }
    const key = { found: "near.here", failed: "near.denied" }[nearby.state] ?? "near.locating";
    status.replaceChildren(...(nearby.place.trim() ? [] : [h("p", {}, t(key)), nearby.state === "failed" ? h("button", { className: "text-button flush", onclick: () => { nearby.state = "idle"; locate(); nearby.refresh(); } }, t("scan.retry")) : ""]));
  };
  screen.className = "page";
  screen.replaceChildren(h("h1", {}, t("near.title")),
    segmented([["restaurants", t("near.restaurants")], ["shops", t("near.shops")]], nearby.kind, (kind) => { nearby.kind = kind; drawNearby(); }),
    h("input", { type: "search", className: "search", placeholder: t(searchKey), "aria-label": t(searchKey), value: nearby.place, ...typed, enterKeyHint: "done", oninput: (e) => { nearby.place = e.target.value; nearby.refresh(); if (nearby.place.trim().length >= 2) findSuburb(); } }),
    status,
    h("div", { className: "stack" }, google, apple),
    h("div", { className: "card" }, h("div", { className: "row top" }, h("span", { className: "tone-doubtful" }, icon("warning")), h("p", {}, t("near.note")))));
  locate();
  nearby.refresh();
}

const segmented = (options, chosen, onPick) => h("div", { className: "segmented", role: "group" }, options.map(([value, label]) =>
  h("button", { "aria-pressed": String(value === chosen), onclick: () => onPick(value) }, label)));

// ---------- Game ----------

let lastRound = [];

function openGame() {
  const words = (row) => row[settings.language] ?? row.en;
  let round, at, score, picked, isBest;
  const start = () => { round = newRound(lastRound); lastRound = round; at = 0; score = 0; picked = null; isBest = false; };
  start();

  openSheet(({ close, redraw }) => {
    const show = () => { redraw(); const sheet = document.querySelector("dialog.sheet[open]"); sheet.querySelector(".sheet-body").scrollTop = 0; };
    const bar = sheetBar(t("game.title"), h("button", { className: "text-button", onclick: close }, t("common.done")));

    if (at === ROUND) {
      const text = `${t("game.shareText").replace("{score}", `${score}/${ROUND}`)}\n${new URL("./", document.baseURI).href}`;
      const share = async () => {
        try {
          if (navigator.share) await navigator.share({ text });
          else { await navigator.clipboard.writeText(text); toast(t("result.copied")); }
        } catch { /* The person closed the share menu. */ }
      };
      return [bar, h("div", { className: "sheet-body game" },
        h("p", { className: "game-picture", "aria-hidden": "true" }, score >= 8 ? "🏆" : score >= 5 ? "🌟" : "📖"),
        h("p", { className: "game-score", dir: "ltr" }, `${score}/${ROUND}`),
        h("h3", { className: "game-name" }, t(score >= 8 ? "game.great" : score >= 5 ? "game.good" : "game.learn")),
        h("p", { className: "small" }, isBest ? t("game.newBest") : [t("game.best"), " ", h("bdi", {}, `${best.get()}/${ROUND}`)]),
        h("div", { className: "stack" },
          h("button", { className: "button wide", autofocus: true, onclick: () => { start(); show(); } }, t("game.again")),
          h("button", { className: "button wide quiet", onclick: share }, t("game.share"))),
        h("p", { className: "footnote" }, t("game.note"), " ", t("result.unreviewed")))];
    }

    const q = round[at], right = picked === q.answer;
    const answer = (status) => {
      picked = status;
      if (status === q.answer) score++;
      if (at === ROUND - 1 && score > best.get()) { isBest = best.get() > 0; best.set(score); }
      redraw();
      document.querySelector(".game-next").focus({ preventScroll: true });
      document.querySelector(".game-result").scrollIntoView({ block: "start" }); // Only moves on small screens.
    };
    return [bar, h("div", { className: "sheet-body game" },
      h("div", { className: "game-top small" }, h("span", {}, t("game.question"), " ", h("bdi", {}, `${at + 1}/${ROUND}`)), h("span", {}, t("game.score"), " ", h("bdi", {}, String(score)))),
      h("div", { className: "game-track", "aria-hidden": "true" }, h("div", { style: `width:${((at + (picked ? 1 : 0)) / ROUND) * 100}%` })),
      h("p", { className: "game-picture", "aria-hidden": "true" }, q.picture),
      h("h3", { className: "game-name" }, words(q.name)),
      h("ul", { className: "card game-list" }, q.ingredients.map((i) => h("li", {}, h("bdi", {}, words(i))))),
      picked === null
        ? [h("p", { className: "game-ask" }, t("game.ask")), h("div", { className: "game-answers" }, ["halal", "doubtful", "haram"].map((s) => h("button", { className: `answer answer-${s}`, onclick: () => answer(s) }, icon(s), t(`status.${s}`))))]
        : [h("div", { className: "game-result", role: "status" }, seal(q.answer, "small"),
            h("div", {}, h("strong", {}, t(right ? "game.right" : "game.wrong")), h("p", { className: `tone-${q.answer}` }, t("game.itIs"), " ", h("strong", {}, t(`status.${q.answer}`))))),
          h("div", { className: "card" }, q.why.length ? q.why.map((w) => h("div", { className: "row top" }, h("span", { className: `dot dot-${w.level}` }, icon(w.level)), h("div", {}, h("strong", {}, h("bdi", {}, words(w.name))), h("p", { className: "small" }, t(w.reasonKey)))))
            : h("p", { className: "row" }, t("summary.clean"))),
          h("button", { className: "button wide game-next", onclick: () => { at++; picked = null; show(); } }, t(at === ROUND - 1 ? "game.finish" : "game.next"))])];
  });
}

// ---------- History ----------

let historyView = { favourites: false, query: "" };

function drawHistory() {
  const title = (r) => r.input.productName ?? t(`history.untitled.${r.input.source}`);
  const results = h("div", {});
  const fill = () => {
    const q = historyView.query.trim().toLowerCase();
    const shown = history.all().filter((r) => (!historyView.favourites || r.isFavourite) && (!q || `${title(r)} ${r.input.brand ?? ""}`.toLowerCase().includes(q)));
    results.replaceChildren(shown.length ? h("div", { className: "card" }, shown.map((r) => {
      const { status } = check(r.input);
      return h("div", { className: "row history-row" },
        h("button", { className: "history-open", onclick: () => openResult(r.id) }, seal(status, "small"),
          h("span", {}, h("span", { className: "history-title" }, h("bdi", {}, title(r))), h("span", { className: "small" }, h("span", { className: `tone-${status}` }, t(`status.${status}`)), " ", formatDate(r.date))),
          r.isFavourite && h("span", { className: "brand", role: "img", "aria-label": t("history.favourites") }, icon("heart", true))),
        h("button", { className: "icon-button muted", "aria-label": `${t("common.delete")}: ${title(r)}`, onclick: () => { history.delete(r.id); fill(); } }, icon("trash")));
    })) : h("p", { className: "empty" }, t(q ? "history.none" : historyView.favourites ? "history.emptyFavourites" : "history.empty")));
  };
  fill();
  screen.className = "page";
  screen.replaceChildren(h("h1", {}, t("tab.history")),
    h("input", { type: "search", className: "search", placeholder: t("history.search"), "aria-label": t("history.search"), value: historyView.query, ...typed, oninput: (e) => { historyView.query = e.target.value; fill(); } }),
    segmented([[false, t("history.all")], [true, t("history.favourites")]], historyView.favourites, (v) => { historyView.favourites = v; drawHistory(); }),
    results);
}

// ---------- Settings ----------

const picker = (label, options, value, onPick) => h("label", { className: "row spread" }, h("span", {}, label),
  h("select", { onchange: (e) => onPick(e.target.value) }, options.map(([v, text]) => h("option", { value: v, selected: v === value }, text))));

function drawSettings() {
  // Appears once the number arrives, and stays hidden if it can't be loaded.
  const people = h("div", { className: "row spread", hidden: true });
  peopleCount().then((n) => { if (n) { people.replaceChildren(h("span", {}, t("about.people")), h("strong", { className: "people brand" }, formatNumber(n))); people.hidden = false; } });
  const summary = (p) => (p.needs.length ? formatList(NEEDS.filter((n) => p.needs.includes(n)).map((n) => t(`need.${n}`))) : t("family.noAlerts"));
  screen.className = "page";
  screen.replaceChildren(h("h1", {}, t("tab.settings")),
    section(null,
      picker(t("settings.language"), Object.entries(LANGUAGES), settings.language, (v) => { settings.language = v; saveSettings(); drawAll(); }),
      picker(t("settings.labels"), LABEL_LANGUAGES.map((l) => [l, languageName(l)]), settings.labelLanguage ?? settings.language, (v) => { settings.labelLanguage = v; saveSettings(); })),
    h("p", { className: "footnote" }, t("settings.labelsNote")),
    section(null, h("button", { className: "row spread", onclick: openGame }, h("span", {}, t("game.title"), h("span", { className: "small block" }, t("game.about"))), icon("next"))),
    drawTheme(),
    section(t("family.title"), settings.profiles.map((p) => h("button", { className: "row spread", onclick: () => openProfile(p.id) },
      h("span", {}, h("bdi", {}, profileName(p)), h("span", { className: "small block" }, summary(p))), icon("next"))),
      h("button", { className: "row link", onclick: () => { const p = { id: newId(), name: "", needs: [] }; openProfile(p.id, p); } }, t("family.add"))),
    h("p", { className: "footnote" }, t("family.note")),
    section(null, h("button", { className: "row link tone-haram", onclick: () => showMessage("settings.clearNote", { titleKey: "settings.clear", action: { key: "settings.clear", run: () => history.clear() } }) }, t("settings.clear"))),
    h("p", { className: "footnote" }, t("settings.clearNote")),
    !matchMedia("(display-mode: standalone)").matches && section(t("settings.install"), h("p", { className: "row" }, t("settings.installNote"))),
    canSendFeedback && section(t("feedback.title"), h("button", { className: "row link", onclick: () => openFeedback() }, t("feedback.open"))),
    section(t("settings.about"), people, h("p", { className: "row" }, t("result.disclaimer")), h("p", { className: "row" }, t("settings.privacy"), canSendFeedback && ` ${t("feedback.privacy")}`, countsVisitors && ` ${t("about.counting")}`), h("p", { className: "row" }, t("settings.data")),
      h("a", { className: "row link", href: "https://world.openfoodfacts.org", target: "_blank", rel: "noopener noreferrer" }, "Open Food Facts")));
}

/** `draft` is a new person, saved only once they have a name. */
function openProfile(id, draft) {
  openSheet(({ close }) => {
    const profile = draft ?? settings.profiles.find((p) => p.id === id);
    const save = () => { if (!draft) saveSettings(); };
    const toggle = (need) => h("label", { className: "row spread" }, h("span", {}, t(`need.${need}`)),
      h("input", { type: "checkbox", className: "switch", checked: profile.needs.includes(need), onchange: (e) => { profile.needs = e.target.checked ? [...profile.needs, need] : profile.needs.filter((n) => n !== need); save(); } }));
    const done = h("button", { className: "text-button", disabled: Boolean(draft), onclick: () => { if (draft) { settings.profiles.push(draft); saveSettings(); } close(); } }, t("common.done"));
    return [
      sheetBar(draft ? t("family.add") : profileName(profile), draft ? h("button", { className: "text-button", onclick: close }, t("common.cancel")) : done, draft ? done : []),
      h("div", { className: "sheet-body" },
        section(null, h("label", { className: "row" }, h("span", { className: "visually-hidden" }, t("family.name")),
          h("input", { type: "text", className: "plain", placeholder: t("family.name"), value: profile.name, maxLength: 40, ...typed, autocomplete: "off", oninput: (e) => { profile.name = e.target.value.trim(); if (draft) done.disabled = !profile.name; save(); } }))),
        section(t("settings.diet"), ["vegetarian", "vegan"].map(toggle)),
        section(t("settings.allergies"), NEEDS.filter((n) => n !== "vegetarian" && n !== "vegan").map(toggle)),
        h("p", { className: "footnote" }, t("settings.alertsNote")),
        !draft && settings.profiles.length > 1 && section(null, h("button", { className: "row link tone-haram", onclick: () => { settings.profiles = settings.profiles.filter((p) => p.id !== id); saveSettings(); close(); } }, t("family.delete")))),
    ];
  }, drawSettings);
}

// ---------- Feedback ----------

/** Unsent feedback is kept until the app closes, so leaving the form by accident loses nothing. */
const drafts = new Map();

/** `record` is the scan the feedback is about, if any. */
function openFeedback(record) {
  const id = record?.id ?? "general";
  const draft = drafts.get(id) ?? { kind: record ? "result" : "idea", message: "", email: "", include: true };
  drafts.set(id, draft);
  // Written in English, whatever the app's language, because the app's owner reads it.
  const verdict = record && check(record.input);
  const details = record && [
    ["Checked as", record.input.kind === "beauty" ? "cosmetics" : "food"], ["Product", record.input.productName], ["Brand", record.input.brand], ["Barcode", record.input.code], ["Checked by", record.input.source],
    ["Result", verdict.status], ["Flagged", verdict.findings.filter((f) => f.level !== "note").map((f) => f.term).join(", ")],
    ["Ingredients", record.input.ingredients ?? record.input.packText],
  ].filter(([, value]) => value).map(([name, value]) => `${name}: ${value}`).join("\n").slice(0, 4000);
  let sending = false;

  openSheet(({ close }) => {
    const button = h("button", { className: "button wide", type: "submit" }, t("feedback.send"));
    const update = () => { button.disabled = sending || draft.message.trim().length < 3; button.textContent = t(sending ? "feedback.sending" : "feedback.send"); };
    const trap = h("input", { type: "checkbox", tabIndex: -1, autocomplete: "off" }); // Only spam robots tick this.
    const email = h("input", { type: "email", className: "search", placeholder: t("feedback.email"), "aria-label": t("feedback.email"), value: draft.email, maxLength: 200, autocomplete: "email", ...typed, oninput: (e) => { draft.email = e.target.value; } });

    async function submit(event) {
      event.preventDefault();
      if (sending || button.disabled || !email.reportValidity()) return;
      sending = true;
      update();
      const sent = await sendFeedback({ kind: draft.kind, message: draft.message.trim(), email: draft.email.trim(), details: draft.include ? details : null, language: settings.language, trap: trap.checked });
      sending = false;
      update();
      if (!sent) return showMessage(navigator.onLine ? "feedback.failed" : "feedback.offline", { titleKey: "feedback.failedTitle" });
      drafts.delete(id);
      close();
      showMessage("feedback.thanks", { titleKey: "feedback.sent" });
    }

    const form = h("form", { noValidate: true, onsubmit: submit },
      section(null, picker(t("feedback.kind"), ["result", "problem", "idea", "other"].map((k) => [k, t(`feedback.${k}`)]), draft.kind, (v) => { draft.kind = v; })),
      h("textarea", { value: draft.message, rows: 6, maxLength: 3000, placeholder: t(record ? "feedback.hintResult" : "feedback.hint"), "aria-label": t("feedback.message"), ...typed, oninput: (e) => { draft.message = e.target.value; update(); } }),
      email, h("p", { className: "footnote" }, t("feedback.emailNote")),
      details && section(null, h("label", { className: "row spread" }, h("span", {}, t("feedback.include")),
        h("input", { type: "checkbox", className: "switch", checked: draft.include, onchange: (e) => { draft.include = e.target.checked; shown.hidden = !draft.include; } }))),
      h("div", { className: "visually-hidden", "aria-hidden": "true" }, trap),
      button, h("p", { className: "footnote" }, t("feedback.privacy")));
    const shown = h("p", { className: "row label-text small", dir: "auto", hidden: !draft.include }, details ?? "");
    if (details) form.querySelector(".switch").closest(".card").append(shown);
    update();
    return [sheetBar(t("feedback.title"), h("button", { className: "text-button", onclick: close }, t("common.cancel"))), h("div", { className: "sheet-body feedback" }, form)];
  });
}

/** Colours come from app.css. "auto" follows the phone's own light or dark setting. */
function applyTheme() {
  const root = document.documentElement;
  root.dataset.theme = settings.theme;
  if (settings.mode === "auto") delete root.dataset.mode; else root.dataset.mode = settings.mode;
  document.querySelector('meta[name="theme-color"]').content = getComputedStyle(root).getPropertyValue("--deep").trim();
}

function drawTheme() {
  const choose = (key, value) => { settings[key] = value; saveSettings(); applyTheme(); const y = window.scrollY; drawSettings(); window.scrollTo(0, y); };
  return section(t("theme.title"),
    h("div", { className: "swatches", role: "group", "aria-label": t("theme.colour") }, THEMES.map((name) => {
      const button = h("button", { className: "swatch", "aria-pressed": String(name === settings.theme), onclick: () => choose("theme", name) }, t(`theme.${name}`));
      button.dataset.theme = name;
      return button;
    })),
    segmented(MODES.map((mode) => [mode, t(`theme.${mode}`)]), settings.mode, (mode) => choose("mode", mode)));
}

// ---------- Start ----------

function drawAll() {
  document.documentElement.lang = settings.language;
  document.documentElement.dir = isRTL() ? "rtl" : "ltr";
  document.title = t("app.name");
  tabs.replaceChildren(...TABS.map((name) => h("button", { "aria-current": name === tab ? "page" : null, onclick: () => { tab = name; drawAll(); window.scrollTo(0, 0); } }, icon(name), h("span", {}, t(`tab.${name}`)))));
  tabs.hidden = tab === "welcome";
  ({ welcome: drawWelcome, scan: drawScan, nearby: drawNearby, history: drawHistory, settings: drawSettings })[tab]();
  updateCamera();
}

document.addEventListener("visibilitychange", () => { updateCamera(); if (!document.hidden && camera.state === "off") drawScan(); });
applyTheme();
drawAll();
scanLoop();
countVisit();
if ("serviceWorker" in navigator) {
  // When a new version arrives, switch to it straight away unless the person is in the middle of something.
  const hadVersion = Boolean(navigator.serviceWorker.controller);
  navigator.serviceWorker.addEventListener("controllerchange", () => { 
    if (!hadVersion || busy.on || document.querySelector("dialog[open]")) return;
    try { if (tab !== "welcome") sessionStorage.setItem("halalhai.updating", "yes"); } catch { /* It opens on the welcome screen instead. */ }
    location.reload();
  });
  navigator.serviceWorker.register("sw.js").catch(() => {});
}

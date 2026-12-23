// Reads barcodes and label text. Everything here runs on the person's own device.
import { readBarcodes, prepareZXingModule } from "zxing-wasm/reader";
import { createWorker } from "tesseract.js";

const local = (path) => new URL(path, document.baseURI).href;
prepareZXingModule({ overrides: { locateFile: (path) => (path.endsWith(".wasm") ? local("vendor/zxing_reader.wasm") : path) } });

const FORMATS = ["EAN13", "EAN8", "UPCA", "UPCE", "ITF", "DataBar", "DataBarExp", "Code128", "QRCode", "DataMatrix"];

export async function readCodes(imageData, thorough = false) {
  const results = await readBarcodes(imageData, { formats: FORMATS, tryHarder: thorough, tryRotate: true, tryInvert: thorough, tryDownscale: thorough, maxNumberOfSymbols: thorough ? 5 : 1 });
  return results.filter((r) => r.isValid).map((r) => r.text);
}

export function toCanvas(source, width, height, crop = [0, 0, width, height], longest = Infinity) {
  const [x, y, w, h] = crop;
  const scale = Math.min(1, longest / Math.max(w, h));
  const canvas = document.createElement("canvas");
  canvas.width = Math.max(1, Math.round(w * scale));
  canvas.height = Math.max(1, Math.round(h * scale));
  const context = canvas.getContext("2d", { willReadFrequently: true });
  context.imageSmoothingQuality = "high";
  context.fillStyle = "#fff";
  context.fillRect(0, 0, canvas.width, canvas.height);
  context.drawImage(source, x, y, w, h, 0, 0, canvas.width, canvas.height);
  return canvas;
}

export const pixels = (canvas) => canvas.getContext("2d", { willReadFrequently: true }).getImageData(0, 0, canvas.width, canvas.height);

/** Greys the photo and evens out shadows, so text in a dark corner isn't lost. */
function evenOut(canvas) {
  const { width, height } = canvas;
  const small = toCanvas(canvas, width, height, undefined, Math.max(width, height) / 40);
  const soft = document.createElement("canvas");
  soft.width = width; soft.height = height;
  const softContext = soft.getContext("2d", { willReadFrequently: true });
  softContext.imageSmoothingQuality = "high";
  softContext.drawImage(small, 0, 0, width, height);
  const image = pixels(canvas), a = image.data, b = pixels(soft).data;
  for (let i = 0; i < a.length; i += 4) {
    const grey = a[i] * 0.299 + a[i + 1] * 0.587 + a[i + 2] * 0.114;
    const around = b[i] * 0.299 + b[i + 1] * 0.587 + b[i + 2] * 0.114;
    a[i] = a[i + 1] = a[i + 2] = 128 + ((grey - around) / (around + 12)) * 190;
  }
  canvas.getContext("2d").putImageData(image, 0, 0);
  return canvas;
}

const OCR_CODES = { ar: "ara", ur: "urd", fr: "fra", de: "deu", es: "spa", it: "ita", nl: "nld", tr: "tur", id: "ind", ms: "msa" };
export const LABEL_LANGUAGES = ["en", ...Object.keys(OCR_CODES)];
const readers = new Map();

function getReader(codes, onProgress) {
  let mine = readers.get(codes);
  if (!mine) {
    mine = {};
    mine.ready = (async () => {
      const worker = await createWorker(codes, 1, {
        workerPath: local("ocr/worker.min.js"), corePath: local("ocr"), langPath: local("ocr/lang"), workerBlobURL: false,
        logger: (m) => mine.onProgress?.(m), errorHandler: () => {},
      });
      // Finds blocks of text by itself, and skips the engine's own notes in the console.
      await worker.setParameters({ tessedit_pageseg_mode: "3", debug_file: "/dev/null" });
      return worker;
    })();
    mine.ready.catch(() => readers.delete(codes));
    readers.set(codes, mine);
  }
  mine.onProgress = onProgress;
  return mine.ready;
}

/** Returns { text, confidence, readable }, with confidence from 0 to 100. */
export async function readText(canvas, language, onProgress) {
  const image = evenOut(toCanvas(canvas, canvas.width, canvas.height, undefined, 2600));
  const other = OCR_CODES[language];
  const isArabicScript = language === "ar" || language === "ur";
  // Arabic letters are misread when mixed with English, so those labels are read once in each.
  const passes = !other ? ["eng"] : isArabicScript ? ["eng", other] : [`eng+${other}`];
  // Readers use a lot of memory, so let go of any that are no longer needed.
  for (const [codes, old] of readers) if (!passes.includes(codes)) { readers.delete(codes); old.ready.then((w) => w.terminate(), () => {}); }

  const results = [];
  for (const codes of passes) {
    const { data } = await (await getReader(codes, onProgress)).recognize(image);
    const text = data.text.replace(/[\u200e\u200f\u202a-\u202e]/g, "").trim();
    // An empty page is reported as a confident one.
    results.push({ text, confidence: text ? data.confidence : 0 });
  }
  const [english, second] = results;
  if (!second || english.confidence >= second.confidence) return { ...english, readable: english.confidence >= 75 };
  // Additive numbers are printed in Latin letters, so take those from the English pass.
  // The Arabic pass turns "(E471)" into "(471ح)", which counts as well.
  const garbled = [...second.text.matchAll(/\(\s*\p{Script=Arabic}?\s?(\d{3,4})\s?\p{Script=Arabic}?\s*\)/gu)].map((m) => `E${m[1]}`);
  const numbers = [...new Set([...(english.text.match(/\bE\s?\d{3,4}[a-i]?\b/g) ?? []), ...garbled])];
  return { text: [second.text, numbers.join(", ")].filter(Boolean).join("\n"), confidence: second.confidence, readable: second.confidence >= 70 };
}

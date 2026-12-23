// Builds the web app into web/dist. Run with: npm run build
import { build } from "esbuild";
import { cp, mkdir, readFile, rm } from "node:fs/promises";
import { createHash } from "node:crypto";

process.chdir(import.meta.dirname);
await rm("dist", { recursive: true, force: true });
await cp("public", "dist", { recursive: true });
const shared = { bundle: true, minify: true, target: ["es2022", "safari16.4"], logLevel: "warning", legalComments: "linked" };
await build({ ...shared, entryPoints: ["src/main.js"], format: "esm", outfile: "dist/app.js" });

const hash = createHash("sha256");
for (const file of ["dist/app.js", "dist/app.css", "dist/index.html"]) hash.update(await readFile(file));
await build({ ...shared, entryPoints: ["src/sw.js"], outfile: "dist/sw.js", define: { VERSION: JSON.stringify(hash.digest("hex").slice(0, 10)) } });

// The barcode and label readers are served from the app itself, so photos and visits stay private.
await mkdir("dist/vendor");
await mkdir("dist/ocr/lang", { recursive: true });
await cp("node_modules/zxing-wasm/dist/reader/zxing_reader.wasm", "dist/vendor/zxing_reader.wasm");
await cp("node_modules/tesseract.js/dist/worker.min.js", "dist/ocr/worker.min.js");
for (const kind of ["", "-simd", "-relaxedsimd"]) await cp(`node_modules/tesseract.js-core/tesseract-core${kind}-lstm.wasm.js`, `dist/ocr/tesseract-core${kind}-lstm.wasm.js`);
for (const code of ["eng", "ara", "urd", "fra", "deu", "spa", "ita", "nld", "tur", "ind", "msa"]) await cp(`node_modules/@tesseract.js-data/${code}/4.0.0_best_int/${code}.traineddata.gz`, `dist/ocr/lang/${code}.traineddata.gz`);
console.log("Built web/dist");

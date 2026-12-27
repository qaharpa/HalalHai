// Writes the game's foods for the iPhone app. Run after changing web/src/game.js:  node web/tools/export-game.mjs
import { build } from "esbuild";
import { writeFile } from "node:fs/promises";
const here = (path) => new URL(path, import.meta.url);
const { outputFiles } = await build({ entryPoints: [here("../src/game.js").pathname], bundle: true, format: "esm", write: false });
const { QUESTIONS } = await import("data:text/javascript;base64," + Buffer.from(outputFiles[0].text).toString("base64"));
const foods = QUESTIONS.map(({ picture, name, ingredients, answer }) => ({ picture, name, ingredients, answer }));
await writeFile(here("../../HalalLens/Resources/Game.json"), JSON.stringify(foods, null, 1) + "\n");
console.log(`${foods.length} foods`);

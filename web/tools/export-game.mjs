// Writes the game's foods for the iPhone app. Run after changing web/src/game.js:  node web/tools/export-game.mjs
import { writeFile } from "node:fs/promises";
import { QUESTIONS } from "../src/game.js";
const foods = QUESTIONS.map(({ picture, name, ingredients, answer }) => ({ picture, name, ingredients, answer }));
await writeFile(new URL("../../HalalLens/Resources/Game.json", import.meta.url), JSON.stringify(foods, null, 1) + "\n");
console.log(`${foods.length} foods`);

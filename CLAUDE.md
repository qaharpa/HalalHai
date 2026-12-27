# Halal Hai?

There are two versions: the iPhone app (`HalalLens/`, SwiftUI) and the web app (`web/`).

- **Keep them in step.** The owner wants both on the latest version at all times. Make every fix, feature and wording change in both, in the same piece of work, and release both: pushing to `main` publishes the web app, and the workflow "2. Send to TestFlight" sends the iPhone app. If something can't be done in one of them, say so plainly.
- The halal rules live in `HalalLens/Core`. After changing them, run `web/tools/export-rules.sh`. After changing the cosmetics rules in `web/src/beauty.js`, run `node web/tools/export-beauty.mjs` (inside `web/`). After changing the game's foods, run `node web/tools/export-game.mjs`.
- Every text needs English, Arabic, Urdu and French.
- Keep the question mark in the name "Halal Hai?".
- Never ask for or store Apple passwords, keys or sign-in codes here.

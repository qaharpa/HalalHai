# Halal Hai?

The iPhone files keep their original name, `HalalLens`. People who use the app never see it.

This project moved here from `qaharpa/HalalLens`. Keep that project: it sends people from the old address to the new one.

A web app and an iPhone app (iOS 17 or later) that check whether food is halal from a barcode, QR code, photo, ingredients label or typed list.

## The web app (free)

The `web` folder holds a version that runs in a phone's browser: **https://qaharpa.github.io/HalalHai/**

- **To publish it the first time:** open **Settings > Pages** in this repository and set **Source** to **GitHub Actions**. Then open **Actions**, choose "3. Publish the web app" and press **Run workflow**. After that, it publishes itself whenever the web app changes.
- **To put it on a phone:** open the link in Safari on iPhone, tap **Share**, then **Add to Home Screen**. On Android, use the browser menu.
- **Differences from the iPhone app:** it doesn't guess what a food is from its appearance, Nearby opens a maps app, and Urdu labels usually need to be typed.
- **Halal Hai? The Game** is in `web/src/game.js`. Its answers come from the scanner's rules, so they change when the rules do. The iPhone app does not have it yet.
- **Cosmetics, perfume, toothpaste and mouthwash** are checked with separate rules in `web/src/beauty.js`, using openbeautyfacts.org for barcodes. The iPhone app does not have this yet. A scholar has not reviewed these rules.
- **Feedback** goes to your email through web3forms.com. Put your access key in `web/src/config.json`. Without a key, the feedback buttons are hidden.
- **The number of people** in Settings comes from goatcounter.com. Put your site code in `web/src/config.json`. It counts browsers, so it is approximate.
- **If you change the halal rules** in `HalalLens/Core`, run `sh web/tools/export-rules.sh` so the web app gets them too. It needs a Swift compiler.

# The iPhone app

## Part 1: see the app without a Mac (free)

GitHub lends you a Mac in the cloud. Do this on any computer, in a web browser.

1. Make a free account at github.com, then create a new repository. Choose **Public** for free Mac time. Anyone can then see the code. With **Private**, Mac time comes out of a limited free allowance.
2. Unzip `HalalLens.zip`. On the new repository page, choose **uploading an existing file**, and drag in everything that is *inside* the HalalLens folder, including `.github`. Press **Commit changes**. On Windows, `.github` shows normally. On other computers it may be hidden.
3. Open the **Actions** tab. "1. Check the app and take screenshots" starts by itself.
4. A green tick means it built. Open the run and download **screenshots** at the bottom of the page.
5. A red cross means something needs fixing. Open the run, copy the lines under "Copy these lines to Claude", and paste them into the chat.

## Part 2: put it on your iPhone (needs a paid Apple Developer account)

1. Join the Apple Developer Program at developer.apple.com, or in the Apple Developer app on your iPhone.
2. At developer.apple.com/account, note your **Team ID** under Membership details. Under **Identifiers**, add an App ID with a bundle ID such as `com.yourname.halalhai`.
3. At appstoreconnect.apple.com, open **Apps**, press **+**, and create an app with that bundle ID.
4. In App Store Connect, open **Users and Access > Integrations > App Store Connect API**. Create a key with **Admin** access, download the `.p8` file, and note the Key ID and Issuer ID. The file can be downloaded only once. Never put it in the repository or share it in a chat.
5. In your GitHub repository, open **Settings > Secrets and variables > Actions** and add five repository secrets:

| Name | Value |
|---|---|
| `BUNDLE_ID` | The bundle ID from step 2 |
| `TEAM_ID` | Your Team ID |
| `ASC_KEY_ID` | The Key ID |
| `ASC_ISSUER_ID` | The Issuer ID |
| `ASC_KEY` | All the text inside the `.p8` file |

6. In the **Actions** tab, choose "2. Send to TestFlight" and press **Run workflow**.
7. When Apple has processed the build, add yourself as an internal tester under **TestFlight** in App Store Connect. Then install Apple's TestFlight app on your iPhone and open Halal Hai? from there.

If you get a Mac later, open `HalalLens.xcodeproj` in Xcode 26 or later instead.

## Before you put it on the App Store

- **Have the rules reviewed.** Ask a halal authority or qualified scholar to check `HalalLens/Core/IngredientRules.swift`, and have fluent speakers check the Arabic, Urdu and French in `HalalLens/Resources/Strings.json`.
- **Add your contact email** in `HalalLens/App/AppConfig.swift`. Open Food Facts asks for it.
- **Check the name.** App Store names must be unique, so "Halal Hai?" may be taken. Keep the question mark: without it, the name says "it is halal".
- **Prepare the listing:** screenshots, description, a support web page and a privacy policy web page.
- **Test with TestFlight** on real packs, then choose that build on the app's page in App Store Connect and press **Add for Review**.
- Keep the Open Food Facts credit in Settings. Its licence requires it.

## How a verdict is reached

1. Any haram ingredient gives **Haram**, even if the pack says halal.
2. Otherwise, a halal certification or claim gives **Halal**.
3. Otherwise, any ingredient with an unstated source gives **Doubtful**, with the reason.
4. A readable ingredient list with nothing flagged gives **Halal**.
5. Anything else gives **Can't confirm**.

A photo of the food alone never gives Haram, and gives Halal only for what looks like a plain fruit or vegetable.

## Rulings to confirm with your reviewer

| Topic | How the app treats it now |
|---|---|
| Added alcohol | Haram |
| Vanilla extract | Doubtful |
| Vinegar, including wine vinegar | Allowed |
| Carmine (E120) and shellac (E904) | Doubtful |
| Meat with no halal statement | Doubtful |
| Cheese, whey and flavourings | Information only, result unchanged |
| Seafood in an ingredient list | Allowed |

## Known limits

- Reading Arabic, Turkish and some other labels from photos depends on the iOS version. Urdu labels may need to be typed.
- Many products are missing from the database, or have no ingredients listed. The app then asks for a photo of the label.
- The Nearby tab shows Apple Maps matches for "halal". They aren't checked, and coverage varies by area.
- "Halal alternatives" only lists products marked halal in the database, so coverage varies by country.

## Where things are

- `Core`: rules, verdicts, allergy checks and barcode parsing
- `Services`: photo reading and product lookup
- `Views`: screens
- `web`: the web app
- `CoreTests`: checks for the rules. The command to run them is at the top of `main.swift`.

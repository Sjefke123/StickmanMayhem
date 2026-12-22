# Nieuwe versie uitbrengen

## De ondertekeningssleutel

De sleutel (`release.keystore`) en het wachtwoord (`signing.env`) staan **niet** in deze repository. Bewaar ze op twee veilige plekken. Zonder deze sleutel kan niemand die het spel al heeft nog een update installeren. Deel ze met niemand.

Zet ze op je computer in `~/stickman-signing/`, of geef een andere map op met `SM_SIGNING_DIR`.

## Stappen

1. Verhoog `VERSION` en `VERSION_CODE` in `game/autoload/app.gd`.
2. Schrijf patchnotes in `website/data/news.json` met de slug `version-1-1-0`.
3. Bouw alles en werk de site bij:

```bash
tools/build.sh
```

```bash
node tools/release_manifest.js && node website/src/build.js
```

4. Draai de tests: `tests/run_game_tests.sh`, `node --test tests/backend.test.js`, `node tests/online_test.js`, `node tests/site_test.mjs`, `tests/update_test.py`.
5. Commit en push.
6. Publiceer: draai **Publish website** op GitHub, of upload de APK in de beheeromgeving. Spelers met een oudere versie krijgen daarna in het spel een scherm met **Overslaan** en **OK**. OK downloadt en installeert de update.

Het spel controleert het bestand met de SHA-256 uit `website/data/releases.json`. De AAB voor Google Play werkt zichzelf niet bij, want dat doet de Play Store.

## Google Play

Upload `build/android/StickmanMayhem.aab` in de Play Console. Daarvoor is een ontwikkelaarsaccount nodig. Google verhoogt elk jaar het verplichte doel-API-niveau. Deze versie gebruikt niveau 35, de standaard van Godot 4.5.1. Controleer in de Play Console of dat nog mag. Zo niet, dan is een nieuwere Godot-versie nodig.

## Wat je nodig hebt om te bouwen

Godot 4.5.1 met exportsjablonen, Java 17 of nieuwer, `apksigner`, `aapt2`, [bundletool](https://github.com/google/bundletool/releases) (pad in `BUNDLETOOL`), Python 3 en Node.js 22. Gradle of Android Studio is niet nodig.

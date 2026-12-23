# Wat is getest en wat niet

## Getest

- **Bewegen en vechten**: lopen, hoge en lage sprong, duikrol, muursprong, combo van drie slagen en opstaan (`tests/run_game_tests.sh basics`).
- **Spel zonder beeld**: natuurkunde, alle bewegingen, wapens, arena's, bazen en modi, uitdagingen, voortgang (ook oude en beschadigde opslag) en 12 vechters tegelijk (`tests/run_game_tests.sh`).
- **Online**: aparte spelers tegen de echte server. Matchmaking, privékamer met code, verbinding weg en weer terug, zelfde winnaar bij beide spelers, rating, weglopen telt als verlies, ranglijst (`tests/online_test.js`).
- **Backend**: accounts, rollen, releases, community en beveiliging (`tests/backend.test.js`).
- **Website** in Chromium: alle links, zoeken, taal en thema, download met controlesom, account, community, meldingen, beheer, browserspel en verbinding met de onlineserver (`tests/site_test.mjs`).
- **APK en AAB**: handtekening, inhoud en versie gecontroleerd met de Android-hulpmiddelen.
- **Bijwerken in het spel** op Linux: overslaan, downloaden, beschadigd bestand weigeren, vervangen, herstarten, voortgang behouden (`tests/update_test.py`).
- **Android-emulators**. De links tonen de laatste uitslag:
  - [Spelen, op Android 11 en 14](https://github.com/Sjefke123/StickmanMayhem/actions/workflows/android.yml)
  - [16 keer weg en terug, op Android 11 tot en met 16](https://github.com/Sjefke123/StickmanMayhem/actions/workflows/android-resume.yml). Dit is de test voor het zwarte scherm. Hij verandert ook telefooninstellingen tijdens het opstarten.
  - [Bijwerken in het spel, op Android 11, 14 en 16](https://github.com/Sjefke123/StickmanMayhem/actions/workflows/android-update.yml)

## Niet getest

- Echte telefoons, dus ook niet REDMAGIC, Samsung, Pixel, Xiaomi of OnePlus. Snelheid op echte hardware is onbekend.
- Echte controllers, en lokaal spelen met meerdere mensen.
- De Windows-versie op een echte Windows-computer, ook het bijwerken daar.
- Firefox en Safari.
- Veel spelers tegelijk op de server.
- Uploaden naar Google Play.

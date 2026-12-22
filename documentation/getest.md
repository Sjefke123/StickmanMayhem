# Wat is getest en wat niet

## Getest

- **Bewegen en vechten**: lopen, hoge en lage sprong, duikrol, muursprong, combo van drie slagen en opstaan (`tests/run_game_tests.sh basics`).
- **Spel zonder beeld**: natuurkunde, alle wapens, alle arena's, alle vijf bazen en survival (`tests/run_game_tests.sh`).
- **Online**: aparte spelers tegen de echte server. Matchmaking, privékamer met code, verbinding weg en weer terug, zelfde winnaar bij beide spelers, ranglijst (`tests/online_test.js`).
- **Backend**: accounts, rollen, releases, community en beveiliging (`tests/backend.test.js`).
- **Website** in Chromium: alle links, zoeken, taal en thema, download met controlesom, account, community, meldingen, beheer, browserspel en verbinding met de onlineserver (`tests/site_test.mjs`).
- **APK en AAB**: handtekening, inhoud en versie gecontroleerd met de Android-hulpmiddelen.
- **Android-emulator**: zie de laatste uitslag van [de workflow Android](https://github.com/Sjefke123/StickmanMayhem/actions/workflows/android.yml).

## Niet getest

- Echte telefoons, dus ook niet REDMAGIC, Samsung, Pixel, Xiaomi of OnePlus. Snelheid op echte hardware is onbekend.
- Echte controllers, en lokaal spelen met meerdere mensen.
- De Windows-versie op een echte Windows-computer.
- Firefox en Safari.
- Veel spelers tegelijk op de server.
- Uploaden naar Google Play.

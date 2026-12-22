# Hoe het spel in elkaar zit

- `core/match.gd` is een gevecht. Het draait lokaal, op de server of als client, met dezelfde regels.
- `core/fighter.gd` is een vechter: tien lichaamsdelen met gewrichten en spieren. Schade maakt de spieren kort slapper.
- `core/bot_brain.gd` (zeven soorten computerspelers) en `core/boss_brain.gd` besturen tegenstanders en bazen.
- `core/challenges.gd` bevat de uitdagingen. De regels van Mayhem-feest staan in `MODS` bovenaan `core/match.gd`.
- `autoload/save.gd` bewaart voortgang, missies, prestaties, winkel en geheimen. Elke opslag gaat eerst naar een tijdelijk bestand en houdt een reservekopie.
- `autoload/tr.gd` en `autoload/tr_nl.gd` bevatten de Nederlandse teksten.
- `arenas/arena_db.gd`, `weapons/weapon_db.gd` en `characters/cosmetic_db.gd` zijn de tabellen waarmee je arena's, wapens en uiterlijk toevoegt.
- `core/match_view.gd` tekent alles en speelt geluid. De server gebruikt dit niet.

## Online

De speler stuurt alleen knopdrukken. De gameserver (`core/game_server.gd`, hetzelfde programma met `-- --server`) rekent alles uit en stuurt 20 keer per seconde een beeld van ongeveer 500 bytes. Na een verbroken verbinding houdt de server je plek 30 seconden vast.

De backend (`backend/src/server.js`) gebruikt alleen wat in Node.js zit. Wachtwoorden zijn gehasht met scrypt en sessies staan alleen als hash in de database. De gameserver bewijst met een geheime sleutel dat uitslagen echt van hem komen. Alleen die uitslagen tellen voor "Gerangschikt", "Online gewonnen" en "Winreeks"; Overleven, Eindeloos en level komen uit het opgeslagen spel van de speler zelf.

Gerangschikt gebruikt een Elo-rating (start op 1000). De server zoekt eerst iemand met een rating dichtbij en zoekt elke seconde wat ruimer.

Tegen valsspelen:

- De server beslist beweging, klappen en schade. Een aangepaste client kan alleen op knoppen drukken.
- Wie wegloopt, krijgt het verlies. Dezelfde twee spelers tellen hoogstens zes keer per dag mee voor de rating.
- Geheime wapens en skins werken online alleen met een account dat ze heeft vrijgespeeld.
- Een opgeslagen spel dat onmogelijk snel groeit, telt niet volledig mee op de ranglijst.
- Zware aanvallen op de server en te veel berichten worden afgeremd. Beheerders kunnen accounts blokkeren.

## Tests

| Opdracht | Test |
| --- | --- |
| `tests/run_game_tests.sh` | natuurkunde, bewegingen, wapens, arena's, bazen, modi, regels, uitdagingen, voortgang, twaalf ragdolls tegelijk |
| `node --test tests/backend.test.js` | accounts, rollen, releases, community, beveiliging |
| `node tests/online_test.js` | echte clients tegen een echte server, met herverbinden, gerangschikt en weglopen |
| `node tests/site_test.mjs` | de site in een echte browser |
| `tests/android_test.sh <apk> <map>` | installeren en spelen op een toestel of emulator via adb |
| `tests/android_resume.sh <apk> <map> 16` | 16 keer weggaan en terugkomen, met controle op een zwart scherm |

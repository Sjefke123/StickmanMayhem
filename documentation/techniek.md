# Hoe het spel in elkaar zit

- `core/match.gd` is een gevecht. Het draait lokaal, op de server of als client, met dezelfde regels.
- `core/fighter.gd` is een vechter: tien lichaamsdelen met gewrichten en spieren. Schade maakt de spieren kort slapper.
- `core/bot_brain.gd` en `core/boss_brain.gd` besturen computerspelers en bazen.
- `arenas/arena_db.gd`, `weapons/weapon_db.gd` en `characters/cosmetic_db.gd` zijn de tabellen waarmee je arena's, wapens en uiterlijk toevoegt.
- `core/match_view.gd` tekent alles en speelt geluid. De server gebruikt dit niet.

## Online

De speler stuurt alleen knopdrukken. De gameserver (`core/game_server.gd`, hetzelfde programma met `-- --server`) rekent alles uit en stuurt 20 keer per seconde een beeld van ongeveer 500 bytes. Na een verbroken verbinding houdt de server je plek 30 seconden vast.

De backend (`backend/src/server.js`) gebruikt alleen wat in Node.js zit. Wachtwoorden zijn gehasht met scrypt en sessies staan alleen als hash in de database. De gameserver bewijst met een geheime sleutel dat uitslagen echt van hem komen. Alleen die uitslagen tellen voor "Online gewonnen"; survival en level komen uit het opgeslagen spel van de speler zelf.

## Tests

| Opdracht | Test |
| --- | --- |
| `tests/run_game_tests.sh` | natuurkunde, alle wapens, alle arena's, alle bazen, survival |
| `node --test tests/backend.test.js` | accounts, rollen, releases, community, beveiliging |
| `node tests/online_test.js` | echte clients tegen een echte server, met herverbinden |
| `node tests/site_test.mjs` | de site in een echte browser |
| `tests/android_test.sh <apk> <map>` | installeren en spelen op een toestel of emulator via adb |

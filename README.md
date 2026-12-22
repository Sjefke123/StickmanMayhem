# StickmanMayhem

Een origineel ragdoll-vechtspel voor Android, Windows, Linux en de browser, met website, onlineserver en beheeromgeving.

## Openen in Godot

1. Installeer [Godot 4.5.1](https://godotengine.org/download/archive/4.5.1-stable/).
2. Kies **Import** en open `game/project.godot`.
3. Druk op F5.

Alle mappen van het spel staan in `game/` en verschijnen onder `res://`. Er zijn geen plugins of extra downloads nodig. GitHub Actions controleert bij elke push of een verse kopie zonder fouten opent.

## Wat staat waar

| Map | Inhoud |
| --- | --- |
| `game/` | Het Godot-project |
| `build/android/` | `StickmanMayhem.apk`, `StickmanMayhem.aab` en een debug-APK |
| `build/windows/`, `build/linux/`, `build/web/` | Versies voor Windows, Linux en browser |
| `website/` | De site (Engels en Nederlands). Bron: `website/src/build.js` |
| `backend/` | API, accounts, beheer en doorgeefluik naar de gameserver |
| `documentation/` | Handleidingen |
| `tests/`, `tools/` | Tests en bouwscripts |

## Handleidingen

- [Installeren op Android](documentation/android-installeren.md)
- [Website en server online zetten](documentation/online-zetten.md)
- [Nieuwe versie uitbrengen](documentation/nieuwe-versie.md)
- [Beheeromgeving](documentation/beheer.md)
- [Hoe het spel in elkaar zit](documentation/techniek.md)
- [Wat is getest en wat niet](documentation/getest.md)

## Alles op je eigen computer starten

Nodig: Node.js 22.13 of nieuwer en Godot 4.5.1.

```bash
SM_GAME_BIN=godot SM_GAME_ARGS="--path game" node backend/src/server.js
```

Open daarna http://localhost:8080.

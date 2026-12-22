# Beheeromgeving

Adres: `/admin.html` op je eigen server. Werkt niet op GitHub Pages.

| Rol | Mag |
| --- | --- |
| `player` | gewoon spelen |
| `moderator` | overzicht, meldingen, community, spelers blokkeren |
| `editor` | ook nieuws, patchnotes, media en releases bekijken |
| `admin` | ook releases uploaden en publiceren, rollen geven en instellingen wijzigen |

De server controleert de rol bij elke actie. Belangrijke acties komen in een logboek op het overzicht.

- **Releases**: een nieuwe versie begint als concept. Na het uploaden berekent de server zelf de SHA-256. Pas na **Publiceren** zien spelers hem.
- **Instellingen**: een mededeling verschijnt op de site en in het spel. Bij onderhoud kan niemand een nieuw onlinegevecht beginnen.
- **Overzicht**: alle cijfers zijn echt gemeten. Antwoordt de gameserver niet, dan staat dat er.

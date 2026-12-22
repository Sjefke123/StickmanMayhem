# Website en server online zetten

Er zijn twee manieren. Je kunt met A beginnen en later B toevoegen.

| | A: alleen de site | B: alles |
| --- | --- | --- |
| Site, browserspel, downloads, updatemelding | ja | ja |
| Online spelen, gerangschikt, profielen, accounts, ranglijst, community, beheer | nee, de site zegt dat eerlijk | ja |
| Nodig | GitHub Pages | een server die altijd aanstaat |

## A. GitHub Pages

1. De repository moet openbaar zijn, of je hebt een betaald GitHub-abonnement.
2. Ga naar **Settings > Pages** en kies bij **Source** voor **GitHub Actions**.
3. Ga naar **Actions > Publish website > Run workflow**.

Het adres wordt `https://sjefke123.github.io/StickmanMayhem/`. Dat adres staat ook in `game/server_config.json`, zodat het spel daar kijkt of er een nieuwe versie is.

## B. Eigen server

Nodig: een VPS of containerhost met minstens 1 GB geheugen, een vaste schijf, en liefst een domeinnaam met https.

Met Docker, vanuit de hoofdmap:

```bash
docker build -t stickmanmayhem .
```

```bash
docker run -d --name mayhem --restart unless-stopped -p 127.0.0.1:8080:8080 -v mayhem-data:/data -e PUBLIC_URL=https://jouwdomein.nl -e TRUST_PROXY=1 stickmanmayhem
```

Zet er een webserver met https voor. Met [Caddy](https://caddyserver.com) is dit het hele bestand `/etc/caddy/Caddyfile`:

```
jouwdomein.nl {
    reverse_proxy 127.0.0.1:8080
}
```

Zet `TRUST_PROXY=1` alleen aan als er echt zo'n webserver voor staat.

Maak je beheerder. Het wachtwoord wordt gevraagd en komt nergens in de code:

```bash
docker exec -it mayhem node backend/src/cli.js create-admin jouwnaam
```

Log in op `/account.html` en open `/admin.html`.

### Het spel aan je server koppelen

- De browserversie op dezelfde server werkt meteen.
- Voor Android en Windows zet je `"api_base": "https://jouwdomein.nl"` en `"website": "https://jouwdomein.nl"` in `game/server_config.json` en bouw je een nieuwe versie. Testen kan ook zonder nieuwe versie: vul het adres in bij **Instellingen > Serveradres**.
- Staat de site op GitHub Pages en de server ergens anders? Zet het serveradres dan ook in `website/data/site.json` bij `api`.

### Hoeveel spelers

Elk online gevecht wordt helemaal op de server uitgerekend. `SM_MAX_ROOMS` begrenst het aantal gevechten tegelijk (standaard 24). Hoeveel jouw server aankan, moet je daar zelf meten: dat is niet met veel echte spelers getest.

### Reservekopie

Alles staat in het volume `mayhem-data` (database, geüploade versies en media). Maak er regelmatig een kopie van.

### Instellingen

Alle instellingen staan met uitleg in `backend/.env.example`.

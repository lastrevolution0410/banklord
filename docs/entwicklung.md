# Entwicklung

[← Übersicht](README.md) · **Deutsch** · [English](entwicklung.en.md)

## Aufbau

| Teil | Ordner | Technik |
|---|---|---|
| Addon | [`Banklord/`](../Banklord) | Lua 5.1, WoW-API; eine TOC für alle Versionen (`## Interface: 11508, 11509, 16001, 20505, 20506, 50504, 110207, 120005, 120105, 120107`) |
| Website und API | [`backend/`](../backend) | PHP 8.2 ohne Framework, MariaDB/MySQL; Migrationen in `backend/sql/` |
| Desktop-App | [`app/`](../app) | Go 1.23: Setup und Updater (`app/`), Companion (`app/companion`, `app/cmd/companion`) |
| Werkzeuge | [`dev/`](../dev) | Docker-Umgebung, Release-Bau, Simulationen |
| Tests | [`tests/`](../tests) | PHP-HTTP-Tests, Lua-Lade- und Verhaltenstests |

### Wichtige Dateien im Addon

| Datei | Inhalt |
|---|---|
| `Core.lua` | Start, Ereignisse, Befehle |
| `Scanner.lua` | Gildenbank-Scan |
| `Catalog.lua`, `UI.lua`, `Minimap.lua` | Katalog, Fenster, Minikarten-Knopf |
| `Orders.lua` | Warenkorb und Bestellungen im Spiel |
| `Manage.lua` | Bankverwalter: Hinweise, Entnehmen, Versenden, Absprache, Freischaltung |
| `Peer.lua` | Senden und Empfangen im Spiel: Warteschlange, Warenkorb-Übergabe, geteilter Bankbestand |
| `Feedback.lua` | Hilfe & Feedback im Spiel |
| `Locale.lua` | Englische Texte (Deutsch ist der Quelltext) |
| `ServerState.lua`, `Claim.lua` | Nur noch für ältere Companions. Der Companion schreibt in das eigene Addon `Banklord_Data`, damit jede Addon-App den Ordner `Banklord` ersetzen darf |

### Addon-Nachrichten (Gildenkanal)

| Präfix | Zweck |
|---|---|
| `BLNEW1` | `N` neue Bestellung · `C` Reservierung · `D` versendet · `X` freigegeben · `Q` Stand erfragen |
| `BLJOIN1` | `K` öffentlicher Schlüssel eines neuen Mitglieds · `S` Antwort mit Website-Adresse (Flüstern) |
| `BLSYNC1` | Warenkorb-Übergabe zwischen Spielern |
| `BLORDER1` | Bestellung ohne Website: `W`/`M` Bankverwaltung suchen · `P` Nachricht · `K` Empfang bestätigt. Inhalte: `O` Bestellung · `R` Antwort · `X` zurückgezogen |
| `BLSTOCK2` | Bankbestand teilen: `H` „diesen Stand habe ich“ · `G` „bitte senden“ · `P` ein Teilstück |

Alle Nachrichten laufen über `A:CommSend` in `Peer.lua`. WoW erlaubt je Präfix etwa 10 Nachrichten auf einmal, danach eine pro Sekunde. Die Warteschlange hält das ein, wiederholt gebremste Nachrichten und meldet dem Aufrufer, ob sie rausgingen. Nie direkt `SendAddonMessage` aufrufen.

## Lokal starten

Voraussetzung: Docker.

```bash
cd dev && docker compose up -d
docker compose exec php php /app/dev/seed.php
```

Website: <http://localhost:8080>

## Tests

```bash
sh dev/run-tests.sh
```

Prüft PHP-Syntax, HTTP-Abläufe (Bestellungen, Rechte, Freischaltung, Selbst-Update), Lua-Syntax und -Verhalten (Addon lädt, Verwalter-Werkzeuge, Absprache mehrerer Verwalter, Übersetzungen) sowie Go-Tests mit `go vet` für Windows, macOS und Linux.

Jeder Fehler-Fix bekommt einen Test, der ohne den Fix fehlschlägt.

## Eigene Releases

Releases sind mit Ed25519 signiert. Websites und Desktop-Apps nehmen nur Pakete an, die mit dem Projektschlüssel signiert sind. Für einen eigenen Kanal:

1. Schlüssel erzeugen: `cd app && go run ./cmd/release-keygen`
2. Den öffentlichen Schlüssel in `app/update.go` und `backend/src/ReleasePublisher.php` ersetzen.
3. Mit `-ldflags "-X main.updateHost=<dein Host>"` bauen.
4. Release bauen und prüfen:

```bash
python3 -I dev/tools/build_release.py <version>
sh dev/release-sim.sh <version>
```

Den privaten Schlüssel nie ins Repository legen.

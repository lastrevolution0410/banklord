# Auf CurseForge veröffentlichen

## Stand

Angelegt am 30.12.2026, **Project ID 1921404**, Adresse <https://www.curseforge.com/wow/addons/banklord> (öffentlich erst nach der Prüfung durch CurseForge). Verwaltung: <https://authors.curseforge.com/#/projects/1921404>. Erste Datei: Banklord 0.21.0 als Beta.

## Einmal einrichten (Schritte 1 bis 4 sind erledigt)

1. Auf <https://authors.curseforge.com> anmelden und **Create Project** → **World of Warcraft** → **Addons** wählen.
2. Ausfüllen:

| Feld | Wert |
|---|---|
| Name | `Banklord` |
| Summary | `Browse the guild bank anywhere, order items, farm for others and share the stock with your guild.` |
| Main category | `Guild` |
| Additional categories | `Bags & Inventory`, `Mail` (falls angeboten) |
| License | `Custom License`, kurzer Text mit Links zu CC BY-NC-ND 4.0 und `LICENSE-ADDITIONAL-PERMISSIONS.md` |
| Project distribution | `Allow distribution to 3rd party` |
| Logo | `deploy/curseforge/logo-400.png` |
| Description | Inhalt von `deploy/curseforge/description.md` (Markdown) |

3. Bilder aus `deploy/curseforge/screenshots/` hochladen. Bitte ohne echte Spieler- und Gildennamen.
4. Projekt speichern. Die **Project ID** steht danach rechts auf der Projektseite.
5. Unter **API Tokens** einen Schlüssel erzeugen und beides auf dem Mac in `~/.banklord/curseforge.json` ablegen. Den Schlüssel niemals in Git oder in einen Chat schreiben:

```json
{"project": 1921404, "token": "..."}
```

## Bei jeder Version

`dev/tools/build_release.py` legt das Paket unter `dist/Banklord-<Version>/07_CURSEFORGE/` ab. Hochladen:

```bash
python3 -I dev/tools/publish_curseforge.py 1.17.0
```

Ohne `curseforge.json` zeigt das Skript nur, was es hochladen würde. Addon-Versionen unter 1.0.0 gehen als **Beta** raus, ab 1.0.0 als **Release**. Classic Era wird nicht angegeben, weil es dort keine Gildenbank gibt.

## Regeln, auf die wir achten

- Im Paket liegt nur das Addon, kein Programm. In der Beschreibung steht kein Link zu Downloads außerhalb von CurseForge, der Projektlink steht ganz unten.
- Kein Aufruf zu Spenden, keine Werbung, Code offen lesbar (Blizzards Addon-Regeln).
- Beschreibung zuerst auf Englisch, danach Deutsch. Jede Datei hat eine Änderungsliste.

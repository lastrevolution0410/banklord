# Auf CurseForge veröffentlichen

## Einmal einrichten (macht der Projektinhaber)

1. Auf <https://authors.curseforge.com> anmelden und **Create Project** → **World of Warcraft** → **Addons** wählen.
2. Ausfüllen:

| Feld | Wert |
|---|---|
| Name | `Banklord` |
| Summary | `Browse the guild bank anywhere, order items, farm for others and share the stock with your guild.` |
| Main category | `Guild` |
| Additional categories | `Bags & Inventory`, `Mail` (falls angeboten) |
| License | `Custom License`, Text aus `LICENSE` und `LICENSE-ADDITIONAL-PERMISSIONS.md` |
| Logo | `deploy/curseforge/logo-400.png` |
| Description | Inhalt von `deploy/curseforge/description.md` (Markdown) |

3. Bilder aus dem Spiel hochladen. Bitte ohne echte Spieler- und Gildennamen.
4. Projekt speichern. Die **Project ID** steht danach rechts auf der Projektseite.
5. Unter **API Tokens** einen Schlüssel erzeugen und beides auf dem Mac in `~/.banklord/curseforge.json` ablegen. Den Schlüssel niemals in Git oder in einen Chat schreiben:

```json
{"project": 123456, "token": "..."}
```

## Bei jeder Version

`dev/tools/build_release.py` legt das Paket unter `dist/Banklord-<Version>/07_CURSEFORGE/` ab. Hochladen:

```bash
python3 -I dev/tools/publish_curseforge.py 1.16.0
```

Ohne `curseforge.json` zeigt das Skript nur, was es hochladen würde. Addon-Versionen unter 1.0.0 gehen als **Beta** raus, ab 1.0.0 als **Release**.

## Regeln, auf die wir achten

- Im Paket liegt nur das Addon, kein Programm. In der Beschreibung steht kein Link zu Downloads außerhalb von CurseForge, der Projektlink steht ganz unten.
- Kein Aufruf zu Spenden, keine Werbung, Code offen lesbar (Blizzards Addon-Regeln).
- Beschreibung zuerst auf Englisch, danach Deutsch. Jede Datei hat eine Änderungsliste.

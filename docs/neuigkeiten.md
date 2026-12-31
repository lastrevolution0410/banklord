# Neuigkeiten und Pläne

[← Übersicht](README.md) · **Deutsch** · [English](neuigkeiten.en.md)

Was fertig ist, was gerade neu dazukam und was noch geplant ist. Updates kommen automatisch: Die Website spielt sie selbst ein, Addon und Companion aktualisieren sich auf jedem PC. Im Spiel reicht danach meist ein `/reload`.

**Anleitungen:** [Für Mitglieder](mitglieder.md) · [Für Bankverwalter](bankverwalter.md) · [Häufige Fragen](faq.md)

---

## In Planung

Ideen ohne festen Termin. Wünsche gern über **Hilfe & Feedback → Idee vorschlagen** auf der Website oder `/bl hilfe` im Spiel.

| Idee | Worum es geht |
|---|---|
| macOS und Linux fertigstellen | Setup, Companion und Updater laufen dort noch als Beta; es fehlen Tests auf echten Geräten |

---

## Fertig

### 1.17.5 – Bankscans werden immer automatisch übernommen (31.12.2026)
- **Kein Freigeben mehr:** Gildenbank öffnen, `/reload`, fertig. Der Bestand auf der Website ist sofort aktuell, in jeder Gilde.
- **Schalter, Passwort und Extra-Code dafür sind weg.** Verbundene PCs laufen einfach weiter.
- **Der Schutz bleibt:** Fehlt plötzlich mehr als ein Drittel des Bestands oder passt ein Scan nicht zu Reservierungen, fragt Banklord unter **Inventur** nach.

### 1.17.4 – „Gegenstand auf dem Server unbekannt“ behoben (31.12.2026)
- **Bestellung kommt an, auch wenn der Bankscan noch nicht freigegeben ist.** Bisher hat die Website sie abgelehnt. Der Bestand selbst ändert sich weiterhin erst mit der Freigabe.
- **Gleicher Gegenstand, anderer Charakter:** WoW schreibt die Stufe des Charakters in jeden Gegenstandslink. Banklord erkennt den Gegenstand jetzt trotzdem wieder. Das hat vorher Bestellungen verhindert und konnte neue Scans blockieren.
- **Kein Scan vorhanden?** Die Bestellung geht nicht mehr verloren. Sie wartet bis zu drei Tage und wird nach dem nächsten Bankscan von selbst nachgereicht. Addon 0.21.4.

### 1.17.3 – Fenster „Gegenstände“ entlastet (31.12.2026)
- **Kein Dauer-Neuaufbau mehr:** Konnte WoW einen Gegenstand nicht laden, hat sich die Liste alle halbe Sekunde neu aufgebaut. Jetzt passiert das höchstens einmal pro Gegenstand.
- **Speicher prüfen:** `/banklord debug` zeigt, wie viel Speicher Banklord und alle Addons zusammen belegen. Der Wert steht auch in Fehlermeldungen. Addon 0.21.3.

### 1.17.2 – Bestellung kommt beim Bankcharakter an (31.12.2026)
- **Main bestellt, Bankcharakter verschickt:** Der Companion bemerkt eine neue Bestellung jetzt nach wenigen Sekunden statt nach bis zu 15. Ist sie beim Umloggen noch unterwegs, steht das unter „Aufträge“, und Banklord bietet an, sie zu laden.
- **Mehrere WoW-Accounts auf einem PC:** Der Companion überträgt jetzt alle Accounts derselben WoW-Installation. Bisher blieben Bestellungen vom zweiten Account liegen. Alte wartende Bestellungen können deshalb jetzt noch ankommen. Bitte storniere sie, wenn du sie nicht mehr brauchst.
- **Abgelehnter Bankscan:** Nimmt die Website einen Scan nicht an, kommen die Bestellungen trotzdem durch.
- **Companion läuft nicht?** Holt niemand die Bestellung ab, sagt Banklord das jetzt deutlich. Addon 0.21.2, Companion 0.18.0.

### 1.17.1 – Bestellungen verschwinden nicht mehr still (31.12.2026)
- **Du siehst, was passiert ist:** Abgelehnte, stornierte und ausgegebene Bestellungen bleiben noch drei Tage im Warenkorb stehen. Zusätzlich steht das Ergebnis einmal im Chat.
- **Nicht angenommen?** Der Grund steht jetzt immer dabei. Eine einzelne unlesbare Bestellung hält die anderen nicht mehr auf.
- **Mehr als sechs Bestellungen:** Offene stehen oben, mit dem Mausrad blätterst du weiter.
- **Für Bankverwalter:** Unter „Aufträge“ steht, wie viele angenommene Bestellungen noch auf dem Weg zur Website sind.
- Fehlermeldungen enthalten jetzt den Weg der Bestellung, ohne Namen und Gegenstände. Addon 0.21.1.

### 1.17 – Bestellen ohne Website (30.12.2026)
- **Alles im Spiel:** Ohne Companion geht deine Bestellung von selbst an die nächste Bankverwaltung, die online ist. Sie nimmt mit einem Klick an, und du siehst jeden Schritt im Warenkorb. Das klappt auch in Gilden ganz ohne Website. [Mehr dazu](bankverwalter.md#bestellanfragen-im-spiel)
- **Fächer auswählen:** Beim Teilen des Bestands bestimmst du, welche Bankfächer die Gilde sieht. Das Offiziersfach bleibt privat, wenn du den Haken wegnimmst. [So geht's](bankverwalter.md#bestand-im-spiel-teilen)
- **Bitte einmal neu auswählen:** Wer in 1.16 schon geteilt hat, wird nach dem nächsten Scan nach den Fächern gefragt.
- **Eigenes Daten-Addon:** Der Companion schreibt jetzt in „Banklord_Data“. Bestellstatus und Verbindung bleiben erhalten, egal welche App das Addon aktualisiert. Bitte beide Addons aktiviert lassen.
- Gefragt werden nur Gildenleitung, Offiziere und Bankverwalter. Addon 0.21.0, Companion 0.17.0.

### 1.16 – Bestand direkt im Spiel (30.12.2026)
- **Bankbestand für alle:** Stimmt ein Bankverwalter zu, sieht die ganze Gilde den Bestand im Spiel, auch ohne Website und Companion. [So geht's](bankverwalter.md#bestand-im-spiel-teilen)
- **Zuverlässiger senden:** Bremst WoW die Addon-Nachrichten, gehen sie nicht mehr verloren. Eine Reservierung zwischen Bankverwaltern gilt erst, wenn die Nachricht wirklich raus ist.
- **Bestellen ohne Companion:** Banklord sucht selbst eine Bankverwaltung, die online ist, und übergibt ihr den Warenkorb.
- **Behoben:** Ein Einzelfach-Scan ersetzt nicht mehr den ganzen Bestand. Bei mehreren Gilden erscheint immer der Bestand der richtigen Gilde. Eine unterbrochene Warenkorb-Übergabe bleibt nicht mehr hängen. Bestellungen verschwinden nicht mehr, wenn eine von mehreren Gilden-Websites kurz nicht antwortet.
- Ruhiger im Chat, Eintrag im Addon-Menü an der Minikarte, Vorbereitung für CurseForge. Addon 0.20.0, Companion 0.16.1.

### 1.15 – Hilfe auf jeder Seite (30.12.2026)
- **Hilfe-Knopf:** Oben auf jeder Seite erklärt „❓ Hilfe“ in wenigen Schritten, was du dort tun kannst, und führt zur passenden Anleitung. Im Spiel gibt es dafür das „?“ im Banklord-Fenster.
- **Erste Schritte:** Neue Mitglieder, Bankverwalter und Admins sehen auf einen Blick, was noch einzurichten ist.
- **Bestellungen** sagen jetzt dazu, wie es weitergeht und ob du etwas tun musst.
- **Schnelle Hilfe:** Antworten auf häufige Probleme und wichtige Begriffe unter Mehr → Hilfe & Feedback.
- **Einfachere Sprache:** Inventur und automatische Freigabe ohne Fachwörter erklärt.
- Die [Anleitungen](README.md) haben eine neue Übersicht „Ich will …“. Addon 0.19.0.

### 1.14 – Gesuche (30.12.2026)
- **Gesuche:** Mitglieder tragen ein, was sie brauchen und was nicht in der Gildenbank liegt. Andere übernehmen eine Menge mit „Ich farme das“ und melden sie als abgegeben. Auf der Website, im Spiel (neuer Reiter) und auf Wunsch in Discord (unter Einstellungen einschalten). [So geht's](mitglieder.md#gesuche-wer-farmt-was)
- **„Gesucht“ im Tooltip:** Beim Farmen steht direkt am Gegenstand, wenn ihn jemand braucht.
- **Fach aufräumen:** Bankverwalter legen mit einem Klick Stapel zusammen und sortieren das offene Bankfach.
- **Am meisten gebraucht:** Das Kassenbuch zeigt, was die Gilde verbraucht und wie lange der Vorrat noch reicht. Fehlendes wird unter Nachkauf mit einem Klick zum Gesuch.
- Der Katalog im Spiel lässt sich auch nach Seltenheit und Stufe sortieren. Addon 0.18.0, Companion 0.16.0.

### 1.13 – Sicherer im Spiel (30.12.2026)
- 1.13.1: Nach einem WoW-Patch bleibt Banklord nutzbar: Der Update-Dienst passt das Addon von selbst an die neue Spielversion an. Neue Hilfe in den häufigen Fragen: „Banklord ist im Spiel plötzlich weg“. Addon 0.17.1.
- 1.13.0: Addon 0.17.0. Entnahme zählt nur, was wirklich in den Taschen ankommt, und meldet ein erreichtes Tageslimit. Eigene Banklord-Dialoge statt der Blizzard-Fenster (gegen „Banklord wurde geblockt“, vor allem mit Controller). „Jetzt übertragen“ kommt nach einem Kampf von selbst wieder. Gesperrte Aktionen hängen automatisch an Fehlermeldungen. Weniger Chat-Zeilen beim automatischen Scan. WoW Forever: Vor- und Nachnamen auch bei Post, Bestätigung und Absprache der Bankverwalter.

### 1.12 – Konten verwalten (19.11.2026)
- 1.12.20: Betreff der Bestellpost: Gildenname und Bestellnummer statt „Banklord“. Addon 0.16.8.
- 1.12.19: WoW Forever: Gildenbank-Scan klappt jetzt (dort gibt es keinen Realm). Addon 0.16.7.
- 1.12.18: Addon-Version auf 0.16.6 angehoben, damit die Neuerungen aus 1.12.16 und 1.12.17 automatisch im Spiel ankommen.
- 1.12.17: WoW Forever: Charaktere mit Vor- und Nachname werden vollständig erkannt und angezeigt; bereits gespeicherte Charaktere mit nur Vornamen werden automatisch ergänzt.
- 1.12.16: Entnahmefenster an der Gildenbank öffnet nur noch bei offenen Bestellungen. Keine wiederholte Meldung „Gilden- oder Realmzuordnung fehlt“ mehr direkt nach dem Einloggen.
- 1.12.15: Fehlermeldung „Dafür fehlen dir die Rechte“ nach dem Einloggen behoben (Browser-Autofill löste eine Betreiber-Suche aus).
- 1.12.14: Website merkt sich die zuletzt gewählte Gilde (auch nach F5). Verständliche Meldung statt „FORBIDDEN“.
- 1.12.13: Anleitung „Neuen Bankverwalter ernennen“: Registrierung genauer erklärt.
- 1.12.12: Neue Anleitung **„Neuen Bankverwalter ernennen“**: was der neue Verwalter tut und was der Admin tut.
- 1.12.11: **Companion zeigt alle verbundenen Gilden** mit Namen, jede lässt sich einzeln entfernen. Wird ein Zugang auf der Website gesperrt oder gelöscht, erkennt der Companion das und **überträgt dorthin nichts mehr** (vorher versuchte er es alle 15 Sekunden erneut). **Companion übersichtlicher:** Oben steht nur noch der Verbindungscode mit dem richtigen Weg dorthin (Inventur → „Verbindungscode erzeugen“). Ist alles verbunden, steht dort „✓ Verbunden“. Gilden-ID, Schlüssel und Dateipfad liegen eingeklappt unter „Für Experten“.
- 1.12.9: **Companion startet beim Hochfahren still im Hintergrund** – kein Browserfenster mehr bei jedem Windows-Start. Reste der alten Version „WoWGuildBank“ (eigenes Fenster, Terminal, Autostart) werden automatisch entfernt.
- 1.12.8: **Alle Anleitungen überarbeitet** und mit neuen Bildern: Einladungscode, Passwort vergessen, Mitteilungen, Konto & Gilden, Protokoll, Discord-Einstellungen, Installation und der Betreiber-Bereich (Einstellungen, E-Mail, Konten). Die häufigen Fragen haben ein vollständiges Inhaltsverzeichnis, und auf der Hilfe-Seite gibt es die Kachel „Für Gildenleiter“.
- 1.12.7: **Neue [Anleitung für Gildenleiter](gildenleiter.md)** mit Bildern: Gilde kostenlos anmelden, PC verbinden, ersten Bankscan übernehmen, Mitglieder holen. Inventur zeigt bei einer neuen Gilde gleich den Knopf „Verbindungscode erzeugen“, und die Scan-Prüfung ist in einfacher Sprache. Beim Neuladen blitzt die Anmeldeseite nicht mehr kurz auf.
- 1.12.6: Diese Seite ist wieder sauber nach Versionen sortiert.
- 1.12.5: Keine rätselhafte Meldung „LOGIN_REQUIRED“ mehr: Ist die Anmeldung abgelaufen, erscheint einfach wieder die Anmeldeseite mit einem kurzen Hinweis.
- 1.12.4: Aufgeräumte Startseite: Anmelden, „Neu hier?“ und „Gilde anmelden“ sind jetzt Reiter statt einer langen Liste. Passwort vergessen und Einladungscode sitzen direkt unter dem Anmelden-Formular.
- 1.12.3: E-Mail-Versand: versehentliche Leerzeichen vor oder nach dem eingefügten Passwort werden entfernt, und das Formular gibt Tipps, wenn die Anmeldung am Mailserver scheitert.
- 1.12.2: Klappt die Test-E-Mail nicht, sagt die Website jetzt genau, woran es liegt (Server nicht erreichbar, Verschlüsselung, Benutzer/Passwort falsch, Absender abgelehnt) – mit dem Code des Mailservers.
- 1.12.1: **Betreiber → Konten** findet Konten jetzt auch über den Charakternamen und zeigt die Charaktere an; das Suchfeld wird nicht mehr vom Browser vorausgefüllt.
- 1.12.0: **Konten verwalten:** Unter **Betreiber → Konten** sperrt und entsperrt der Betreiber einzelne Konten und setzt Passwörter zurück (Link per E-Mail oder zum Weitergeben). Gesperrte Konten fliegen sofort raus, ihr Companion lädt nichts mehr hoch. Die Betreiber-Einstellungen sind übersichtlicher angeordnet.

### 1.11 – Passwort vergessen (19.11.2026)
- 1.11.0: **Passwort vergessen?** Die Website kann jetzt E-Mails verschicken: Auf der Startseite gibt es einen Link zum Zurücksetzen (eine Stunde gültig, nur einmal nutzbar). Der Betreiber trägt dafür unter **Betreiber → Einstellungen → E-Mail-Versand** ein Postfach ein; das Passwort wird verschlüsselt gespeichert.

### 1.10 – Gildenleiter melden sich selbst an (19.11.2026)
- 1.10.0: **Gildenleiter melden sich selbst an:** Schaltet der Betreiber es ein, steht auf der Startseite „Eigene Gilde kostenlos anmelden“ – Konto und Gilde in einem Schritt, ohne Einladungscode. Mit Tageslimit, Bremse pro Anschluss und Konto-Limit. Der Betreiber kann einzelne Gilden **sperren**.

### 1.9 – WoW Forever (18.11.2026)
- **WoW Forever wird unterstützt:** eigene Spielversion auf der Website, das Setup erkennt den Ordner `_forever_`, Addon, Companion und Wowhead-Links passen dazu. Forever hat keine Realms; Gilden werden dann am Namen erkannt.
- Anleitungsseiten zeigen jetzt auch das Banklord-Symbol im Browser-Tab.
- 1.9.13: Registrieren mit Einladung verlangt jetzt wie alle anderen Wege ein Passwort mit mindestens 14 Zeichen (vorher stand dort 12).
- 1.9.12: Beim Anlegen einer **WoW-Forever-Gilde** fragt die Website nicht mehr nach einem Realm (Forever hat keine).
- 1.9.11: **Gildenbank ohne Bankfach** (z. B. neue Gilde in Forever): statt fünfmal „Anzahl der Bankfächer ist ungültig“ kommt kein Spam mehr; ein Scan von Hand erklärt es in einem Satz. Gold zählt trotzdem.
- 1.9.11: **Mehr bestellen als da ist:** Spiel und Website sagen jetzt sofort „Nur X in der Bank – der Rest bleibt offen, bis nachgefüllt wird“.
- 1.9.11: **Versionshinweis:** Sieht das Addon in der Gilde eine neuere Banklord-Version, sagt es einmal Bescheid (Companion starten, dann `/reload`).
- 1.9.11: **Testkonten:** WoW erlaubt Testkonten keine Addon-Nachrichten. Statt endlos auf die Freischaltung zu warten, verweist das Addon auf eine Einladung für die Website.
- 1.9.10: Die Zierecke oben links überdeckt den Knopf „Gildenbank“ nicht mehr.
- 1.9.9: **Inventur aufgeräumt:** oben steht sofort, ob ein neuer Scan auf Freigabe wartet („Jetzt prüfen“) oder alles aktuell ist. Darunter Prüfen und automatische Freigabe; Companion verbinden, Scan von Hand hochladen und Entwürfe aus dem Spiel stecken unter **„Erweitert“** (öffnet sich von selbst, solange noch kein Companion verbunden ist).
- 1.9.9: **Gildenbank verständlicher:** „Du kannst bestellen: X Stück“ statt Fachbegriffen, ein großer Knopf **„In den Warenkorb“**, Merken und Wunschliste klein darunter, technische Nummern unter „Details“. Noch nicht freigegebene Bestände heißen jetzt auch so.
- 1.9.9: **Nachkauf:** solange noch kein Mindestbestand festgelegt ist, steht das Formular ganz oben.
- 1.9.9: jede Seite beginnt mit einem kurzen **„Was mache ich hier?“**.
- 1.9.8: **Neue Navigation:** Oben stehen groß die drei Hauptwege **Gildenbank · Warenkorb · Meine Bestellungen**. Merkliste, „Konto & Gilden“ und Hilfe & Feedback stecken im Menü **„Mehr“**. Die Verwaltung ist eine ruhige zweite Zeile, der aktive Reiter ist deutlich hervorgehoben.
- 1.9.8: **„Konto & Gilden“:** oben deine Gilden mit Rolle und „Wechseln“; „Einladung einlösen“ und „Eigene Gilde anlegen“ klappen erst beim Klick auf.
- 1.9.8: Der Feedback-Eingang (Meldungen aller Gilden) liegt jetzt beim Betreiber unter **Betreiber → Feedback-Eingang**; Hilfe & Feedback zeigt nur noch Anleitungen, Melden und deine Meldungen.
- 1.9.7: **Übersichtlicher:** Der frühere Reiter „System“ ist aufgeteilt. Gilden-Admins finden Spielversion, Discord und die PCs der Gilde unter **Einstellungen**. Der Betreiber hat einen eigenen Reiter **Betreiber** mit drei Bereichen: **Gilden** (Tabelle mit Suche, Filter nach Spielversion und Seiten), **Einstellungen** (Limit für neue Gilden, Demo) und **Updates & Releases**.
- 1.9.6: **Eigene Gilde anlegen – für jeden:** Gildenleiter und Bankverwalter legen ihre Gilde selbst unter **Konto → „Eigene Gilde anlegen“** an und bekommen danach die nächsten Schritte angezeigt. Wie viele Gilden ein Konto anlegen darf, stellt der Betreiber ein.
- 1.9.6: **Betreiber-Bereich:** Der Betreiber der Website sieht alle Gilden im Auswahlfeld und unter **System**, kann jede öffnen (steht im Protokoll der Gilde) und stellt das Limit ein. Feedback-Eingang, Website-Updates, Demo-Schalter und Release-Schlüssel sind jetzt nur noch für den Betreiber da – Gilden-Admins verwalten nur ihre eigene Gilde.
- 1.9.5: **Ein Konto für mehrere Gilden:** Wer schon angemeldet ist, löst eine Einladung einer weiteren Gilde unter **Konto → „Weiterer Gilde beitreten“** ein – kein zweites Konto mehr nötig. Wer beim Registrieren eine schon vorhandene E-Mail eingibt, bekommt genau diesen Hinweis.
- 1.9.4: Die Anleitungen zeigen jetzt echte Bilder aus dem Spiel (Warenkorb, Gildenbank, Briefkasten, Aufträge). Unter „Aufträge“ steht die Seitenzahl wieder in einer Zeile („1 Auftrag · Seite 1/1“).
- 1.9.3: **Bestellverlauf und Protokoll im Spiel** für Bankverwalter und Offiziere: Aufträge → **Protokoll** (oder `/bl verlauf`, `/bl protokoll`) zeigt die letzten Bestellungen der ganzen Gilde – auch erledigte, abgelehnte und stornierte – und dasselbe Protokoll wie auf der Website.
- 1.9.3: Im Protokoll der Website erscheinen jetzt auch „per Post verschickt“, „abgelaufen“, „über dem Wochenlimit freigegeben“, Beitritte im Spiel und geänderte Bestellregeln verständlich.
- 1.9.2: **Bestellung kommt sicher ins Spiel:** WoW liest die Daten des Companions nur beim Laden. Nach „Jetzt übertragen“ bietet Banklord darum nach etwa 25 Sekunden ein zweites „Jetzt laden“ an – dann ist die Bestellung im Spiel. Die Zahl an der Minikarte bleibt bis dahin stehen.
- 1.9.2: **„Meine Bestellungen“ aufgeräumt:** standardmäßig nur offene Bestellungen; ein Haken bei „Erledigte zeigen“ blendet ausgegebene, abgelehnte und stornierte ein. Der Rechtsklick-Hinweis überdeckt die Dringend-Option nicht mehr.
- 1.9.2: Eine gerade abgeschickte Bestellung zeigt „Unterwegs zur Website – Stand kommt beim nächsten Laden“.
- 1.9.1: **Kassenbuch im Spiel neu:** übersichtliches Fenster mit Übersicht pro Spieler, Gold und Gegenständen in Spalten, Einzahlungen grün, Entnahmen rot, nicht mehr beschreibbar (auch die Einkaufsliste lässt sich nur noch kopieren, nicht mehr ändern). **Gold wie im Spiel** mit Münz-Symbolen und Tausenderpunkt (1.661 ● 57 ● 61 ●) – im Spiel und auf der Website.
- 1.9.1: Pfeile, die im Spiel als leere Kästchen erschienen, sind ersetzt.
- 1.9.1: Im Spiel steht unter **„Meine Bestellungen“** sichtbar „Rechtsklick auf eine Bestellung: stornieren“, sobald etwas stornierbar ist.

### 1.8 – Einfacher geht's nicht (18.11.2026)
- **Kein `/reload` mehr tippen:** An den wichtigen Stellen fragt Banklord im Spiel mit einem Fenster und dem Knopf **„Jetzt übertragen“** – nach der Bestätigung als neues Mitglied, nach einer Bestellung, für Verwalter nach dem Bestätigen eines Mitglieds und beim Schließen des Briefkastens nach dem Versenden. Nie im Kampf.
- **Startseite mit „In 3 Schritten startklar“** und großem Download-Knopf statt eines kleinen Links unten.
- **Klare Hinweise:** Fehlt der Companion, sagt das Addon genau, was zu tun ist. Wer auf die Freischaltung wartet, liest „du musst nichts tun“.
- **Anleitungen mit Bildern,** Schritt für Schritt, mit „Klappt nicht?“-Tabelle. Für Bankverwalter: „Dein Alltag in 3 Schritten“.
- Setup und Companion erklären nur noch den einfachen Weg (WoW starten → „Verbinden“).
- 1.8.1: **Verwalter-Rolle pro Gilde:** Ein Twink in einer anderen Gilde, in der du nur Mitglied bist, bekommt dort keine Verwalter-Werkzeuge mehr.

### 1.7 – Kassenbuch und „Dringend“ im Spiel (18.11.2026)
- **Kassenbuch im Spiel:** Goldstand der Gildenbank und die letzten Einträge im Addon-Fenster (**Aufträge → Kassenbuch** oder `/bl kasse`).
- **„Dringend“ im Spiel:** Häkchen im Warenkorb oder `/bl bestellen dringend`. Bankverwalter sehen dringende Bestellungen mit rotem **!** ganz oben.
- 1.7.1: **Anleitungen und diese Seite direkt auf der Website,** auch ohne Anmeldung (Links auf der Anmeldeseite, unter **Hilfe & Feedback** und in der Fußzeile). Sie kommen mit jedem Update mit und haben immer denselben Stand wie GitHub.

### 1.6 – Kassenbuch, Bankwert und Discord (18.11.2026)
Vorher haben wir verglichen, was andere Gildenbank-Addons können (z. B. Guild Bank Ledger, Guild Bank Manager, TOGBankClassic, GuildVault), und das Beste übernommen:
- **Kassenbuch:** Gold- und Gegenstandsprotokoll der Gildenbank, dauerhaft gespeichert statt nur der letzten 25 Einträge. Mit Filtern, Beiträgen pro Spieler und CSV-Download.
- **Goldstand und Bankwert:** Gold in der Gildenbank und geschätzter Marktwert aller Gegenstände (TSM oder Auctionator), auch pro Gegenstand.
- **Discord-Benachrichtigungen:** neue Bestellungen, Freigabe nötig, verschickt, unter Mindestbestand.
- **Dringende Bestellungen:** auf der Website als „Dringend“ markierbar, in Aufträgen und Discord sichtbar.
- **Weitere Gilden auf der Website anlegen,** z. B. für eine andere Spielversion.
- **Tooltips in allen Spielversionen:** Die Werte kommen direkt aus dem Spiel; das gilt seit 1.5 für jede Spielversion.

### 1.5 – Spielversionen (18.11.2026)
- **Eine Spielversion pro Gilde:** Retail, MoP Classic, Classic Anniversary oder Classic Era. Ein Konto kann Gilden in mehreren Versionen haben. Gegenstände und Scans werden nie vermischt.
- Die Spielversion wird beim Einrichten gewählt. Admins können sie unter **System** ändern, solange die Gilde noch keinen Bestand hat.
- Wowhead-Links und Symbole passen zur Spielversion der Gilde.
- Companion: Jede Gilde kann die Banklord.lua ihrer eigenen WoW-Installation nutzen (z. B. `_retail_` und `_classic_`).
- 1.5.1: Einrichtung neuer Websites funktioniert wieder ohne Angabe der Spielversion.
- 1.5.2: Diese Seite „Neuigkeiten und Pläne“, verlinkt unter **Hilfe & Feedback** und in der Fußzeile.

### 1.4 – Bestellregeln und Teillieferungen (18.11.2026)
- **Wochenlimit** pro Rolle. Darüber gibt ein Offizier oder Admin frei („Freigabe nötig“).
- **Alte Bestellungen** werden nach einer einstellbaren Zahl von Tagen automatisch storniert. Schon Verschicktes bleibt gebucht.
- **Nur-ansehen-Tabs:** Gegenstände sind sichtbar, aber nicht bestellbar.
- **Teillieferung:** Bankverwalter können einen Teil verschicken, der Rest bleibt offen.
- **Hinweis im Spiel**, sobald deine Bestellung unterwegs ist.
- **Stornieren im Spiel:** Rechtsklick auf die eigene Bestellung oder `/bl stornieren <Nr>`.
- **Tooltip:** zeigt „Gildenbank: 20“ an jedem Gegenstand (in den Einstellungen abschaltbar).
- **Einkaufsliste** für Bankverwalter, kopierbar für Auctionator und TSM (`/bl einkauf`).
- 1.4.1: Fehler bei Teillieferungen und abgelaufenen Bestellungen behoben. Website übersichtlicher: Bestellregeln unter **Aufträge**, Konto und System neu gegliedert.

### 1.3 – Hilfe und bessere Bedienung (18.11.2026)
- **Hilfe & Feedback** im Spiel und auf der Website: Fehler melden, Ideen vorschlagen, Sprache anfragen.
- Bankverwalter können Bestellungen im Spiel **ablehnen**. Volle Taschen unterbrechen das Entnehmen sauber; beim nächsten Mal wird nur der Rest geholt.
- Übersichtlicheres Fenster im Spiel: Aufträge-Tabelle mit Status und einer Aktion pro Bestellung.
- Minimap-Knopf zeigt die Zahl offener Bestellungen und blinkt bei neuen.
- Scans aller Bankverwalter, Offiziere und Admins werden angenommen; automatischer Abgleich für Scans bis 12 Stunden.
- Companion und Updater: ein Desktop-Symbol, keine aufblitzenden Fenster, Speichern hängt nicht mehr.

### 1.2 – Beitritt im Spiel (18.11.2026)
- **Freischalten per Bestätigung im Spiel**, ohne Codes abzutippen.
- Bankverwalter verschicken eine Bestellung nie doppelt.

### 1.1 – Bankverwalter im Spiel (18.11.2026)
- **Werkzeuge für Bankverwalter im Spiel:** entnehmen, verschicken, automatisch buchen.
- Empfänger-Charakter ist bei Bestellungen über die Website Pflicht.
- Mehrere Gilden auf einem PC, Zeiten in Ortszeit.
- Setup mit Programmsymbol und Hinweis zur Windows-Warnung.

### 1.0 – Erste Version (17.11.2026)
- **Katalog** der Gildenbank auf der Website, mit Suche, Kategorien und Wunschmengen.
- **Bestellen** auf der Website und im Spiel, Bestellungen prüfen, freigeben und ablehnen.
- **Inventur** per Addon-Scan, Abgleich auf dem Server, Mindestbestände und Nachkauf.
- **Ein Setup** für Addon, Companion und automatische Updates; signierte Updates.
- **Selbst hosten** mit Einrichtungsseite; die Website aktualisiert sich selbst (mit Backup).
- Öffentliche **Demo** mit Beispielgilde, Website auf Deutsch und Englisch.

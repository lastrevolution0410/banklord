# Anleitung für Bankverwalter

[← Übersicht](README.md) · **Deutsch** · [English](bankverwalter.en.md)

Diese Anleitung gilt für alle mit der Rolle **Bankverwalter**, **Offizier** oder **Admin**. Einrichten wie in der [Anleitung für Mitglieder](mitglieder.md#einmal-einrichten); die Rolle vergibt ein Admin auf der Website unter **Mitglieder**.

## Inhalt

1. [Neuen Bankverwalter ernennen](#neuen-bankverwalter-ernennen)
1. [Kurz: Dein Alltag in 3 Schritten](#kurz-dein-alltag-in-3-schritten)
1. [Neue Bestellungen bemerken](#neue-bestellungen-bemerken)
2. [An der Gildenbank: entnehmen](#an-der-gildenbank-entnehmen)
3. [Am Briefkasten: versenden](#am-briefkasten-versenden)
4. [Bestand im Spiel teilen](#bestand-im-spiel-teilen)
4. [Bestellanfragen im Spiel](#bestellanfragen-im-spiel)
4. [Bankfach aufräumen](#bankfach-aufräumen)
4. [Mehrere Bankverwalter](#mehrere-bankverwalter)
5. [Neue Mitglieder bestätigen](#neue-mitglieder-bestätigen)
6. [Auf der Website](#auf-der-website)
7. [Kassenbuch, Bankwert und Discord](#kassenbuch-bankwert-und-discord)
8. [Zusammen mit anderen Addons](#zusammen-mit-anderen-addons)

---

## Neuen Bankverwalter ernennen

Ein neuer Bankverwalter ist zuerst ein ganz normales Mitglied. Erst danach bekommt er die Rolle. So geht es:

**Was der neue Bankverwalter tut** (einmalig, etwa 5 Minuten):

1. Auf [banklord.mgc-nom.net](https://banklord.mgc-nom.net) unter **„Neu hier?“** das **Windows-Setup** herunterladen und installieren (WoW vorher schließen).
2. WoW starten und mit seinem Charakter der Gilde einloggen.
3. Sobald ein Bankverwalter oder Admin online ist, wird er im Spiel **automatisch bestätigt**. Im Companion auf **„Verbinden“** klicken. Danach öffnet sich die Website: **E-Mail, Anzeigename und Passwort** festlegen. Das ist seine Registrierung, ein extra Anmelden auf der Website ist nicht nötig.

   ![Companion mit dem Knopf „Verbinden“](assets/companion-freischalten.webp)

Genauer steht das in der [Anleitung für Mitglieder](mitglieder.md#einmal-einrichten). Lange niemand online? Dann schickt ihm ein Admin eine Einladung (Website → **Mitglieder**).

**Was du als Admin tust:**

4. Website → **Mitglieder** → beim neuen Mitglied die Rolle **„Bankverwalter“** wählen.

   ![Mitglieder und Rollen auf der Website](assets/website-mitglieder.webp)

5. Im Spiel: Damit er wirklich entnehmen kann, braucht sein **Gildenrang** in WoW das Recht, Gegenstände aus den Bankfächern zu nehmen (Gildenverwaltung → Ränge).

**Zum Schluss:** Der neue Bankverwalter tippt im Spiel einmal `/reload`. Ab jetzt sieht er die Bestellungen an der Gildenbank, und seine Bankscans kommen auf der Website an. Einen eigenen Verbindungscode braucht er **nicht**.

## Kurz: Dein Alltag in 3 Schritten

Mehr brauchst du im Alltag nicht. Alles andere macht Banklord.

### 1. An der Gildenbank: „Alle entnehmen“

Gildenbank öffnen. Neben dem Fenster erscheint Banklord mit allen offenen Bestellungen. **„Alle entnehmen“** klicken – Banklord legt genau die bestellten Mengen in deine Taschen. Dringende Bestellungen stehen mit rotem **!** ganz oben.

![Banklord neben der Gildenbank mit „Alle entnehmen“](assets/ingame-bank.webp)

### 2. Am Briefkasten: „Alle versenden“

Briefkasten öffnen, **„Alle versenden“** klicken. Banklord füllt Empfänger, Betreff und Anhänge aus, du klickst bei jedem Brief nur noch **„Senden“**.

![Banklord am Briefkasten mit „Alle versenden“](assets/ingame-mail.webp)

### 3. Briefkasten schließen: „Jetzt übertragen“

Beim Schließen fragt Banklord, ob es die verschickten Bestellungen an die Website übertragen soll. **„Jetzt übertragen“** klicken – fertig. Die Mitglieder sehen sofort „verschickt“.

![Fenster im Spiel: „2 Bestellung(en) verschickt … Jetzt übertragen“](assets/skizze-popup-manager.webp)

> **Neue Mitglieder:** Wenn du online bist, bestätigt dein Addon neue Mitglieder von selbst. Danach fragt ein Fenster, ob du die Bestätigung übertragen willst – einfach **„Jetzt übertragen“** klicken (außerhalb eines Kampfes).

## Neue Bestellungen bemerken

- **Live:** Bestellt ein Mitglied im Spiel, während du online bist, kommt eine Chatmeldung mit Ton, und der Minikarten-Knopf blinkt mit der Zahl offener Bestellungen.
- **Beim Einloggen:** Bestellungen, die seit deinem letzten Besuch eingegangen sind (auch von der Website), werden nach dem Einloggen angesagt.
- **Liste:** `/banklord bestellungen` zeigt alle offenen Bestellungen.

> Neue Bestellungen von der Website erscheinen im Spiel nach dem nächsten `/reload`, weil WoW Addon-Daten nur beim Laden einliest.
>
> **Mit dem Main bestellt und auf den Bankcharakter umgeloggt?** Steht unter **Aufträge** „gerade unterwegs zur Website“, warte etwa eine halbe Minute und gib `/reload` ein. Bei „noch nicht abgeholt“ prüfe, ob der Companion läuft. Main und Bankcharakter dürfen auf verschiedenen WoW-Accounts liegen, solange beide auf demselben PC in derselben WoW-Installation spielen.

## An der Gildenbank: entnehmen

1. Öffne die Gildenbank. Neben dem Fenster erscheint **„Banklord – offene Bestellungen entnehmen“**.
2. **„Entnehmen“** bei einer Bestellung oder **„Alle entnehmen“**.
3. Banklord sucht die passenden Stapel in allen Fächern, teilt Stapel bei Bedarf und legt genau die bestellte Menge in deine Taschen.
4. Fehlt etwas, steht im Chat, was und wie viel. Diese Bestellung wird wieder freigegeben.

Das Fenster lässt sich verschieben und merkt sich seine Position.

> **Bestand aktualisieren:** Beim Öffnen der Gildenbank scannt Banklord automatisch alle Fächer. Nach `/reload` oder Logout lädt der Companion den Scan hoch. Hat ein Admin unter **Inventur → Automatische Freigabe** den automatischen Abgleich eingeschaltet, übernimmt die Website den Scan jedes Bankverwalters, Offiziers und Admins sofort; sonst wartet er unter **Inventur** auf Bestätigung: **„Jetzt prüfen“**, Liste mit der Bank vergleichen, Passwort eingeben, Haken setzen, **„Bestand übernehmen“**.

![Scan prüfen: Liste, darunter Passwort, Haken und „Bestand übernehmen“](assets/website-scan-pruefen.webp)

## Am Briefkasten: versenden

1. Öffne einen Briefkasten. Es erscheint **„Banklord – Bestellungen versenden“**.
2. **„Versenden“** ist nur aktiv, wenn du alle Gegenstände der Bestellung in den Taschen hast.
3. Banklord füllt **Empfänger**, **Betreff** (`<Gildenname> #<Nummer>`) und die **Anhänge** aus. Du klickst nur noch auf **„Senden“**.
4. Mit **„Alle versenden“** wird nach jedem Brief automatisch der nächste vorbereitet.
5. Nach dem Senden gilt die Bestellung als ausgegeben; das Mitglied wird benachrichtigt. Beim Schließen des Briefkastens bietet Banklord **„Jetzt übertragen“** an, dann ist auch die Website sofort aktuell.

Nur Briefe, die Banklord selbst vorbereitet hat, zählen als Ausgabe. Änderst du den Betreff, wird nichts gebucht.

**Taschen voll?** Banklord stoppt, sagt welche Bestellung erst teilweise entnommen ist, und nimmt beim nächsten „Entnehmen“ nur noch den Rest.

**Teillieferung:** Reicht der Bestand nicht, bietet Banklord „Teil entnehmen“ an. Am Briefkasten verschickst du mit „Teil senden“, was in den Taschen ist. Genau diese Menge wird gebucht, der Rest bleibt für jeden Verwalter offen.

**Mitglied benachrichtigen:** Nach dem Versand bekommt der Empfänger sofort eine Meldung im Spiel, wenn er online ist.

**Wochenlimit:** Bestellungen über dem Limit zeigen „wartet auf einen Offizier“. Offiziere und Administratoren sehen stattdessen „Freigeben“ (im Spiel oder auf der Website unter **Aufträge**). Die Regeln stellt ein Administrator auf der Website unter **Mitglieder → Bestellregeln** ein: Wochenlimits, automatisches Stornieren alter Bestellungen und Nur-ansehen-Tabs.

**Einkaufsliste:** Unter **Aufträge → Einkaufsliste** (oder `/banklord einkauf`) steht, was unter den Mindestbestand gefallen ist – zum Kopieren für Auctionator und TSM. Mindest- und Zielbestand legst du auf der Website unter **Nachkauf** fest; dort gibt es dieselben Listen zum Kopieren.

![Nachkauf auf der Website](assets/website-nachkauf.webp)

**Storniert ein Mitglied** seine Bestellung im Spiel, ist sie bei dir sofort gesperrt.

**Ablehnen:** Im Banklord-Fenster unter **Aufträge** neben jeder Bestellung „Ablehnen“ (mit Rückfrage) oder `/banklord ablehnen <Nr>`. Andere Verwalter sehen die Bestellung sofort als abgelehnt; die Website und das Mitglied erfahren es nach deinem nächsten `/reload`.

---

## Bestand im Spiel teilen

Nach dem ersten vollständigen Scan fragt Banklord: **„Welche Bankfächer darf die Gilde im Spiel sehen?“** Das Fenster erscheint nur bei der Gildenleitung, bei Offizieren und bei Bankverwaltern.

1. Nimm den Haken bei Fächern weg, die nicht alle sehen sollen, zum Beispiel beim Offiziersfach.
2. Klicke auf **„Teilen“**. Fertig.

- Alle mit Banklord sehen die gewählten Fächer im Spiel, auch ohne Website und Companion.
- Abgewählte Fächer verlassen deinen PC auf diesem Weg nicht. Kommt später ein neues Bankfach dazu, wird es erst geteilt, wenn du es auswählst.
- Ändern oder abschalten kannst du das jederzeit unter **„Einstellungen“ → „Geteilte Fächer wählen“**. Schaltest du es ab, verschwindet der Bestand auch bei den anderen, sobald sie online sind.
- Im Kampf und in Instanzen wartet die Übertragung und läuft danach weiter.
- Die Website ist davon unabhängig: Dort sehen Mitglieder wie bisher den hochgeladenen Bestand.

---

## Bestellanfragen im Spiel

Mitglieder ohne Companion bestellen direkt im Spiel. Bist du online, erscheint ein Fenster mit der Bestellung und dem Bestand:

- **„Annehmen“**: Die Bestellung steht unter „Aufträge“ und du gibst sie wie gewohnt aus. Hat deine Gilde eine Website, klickst du vorher auf „Jetzt übertragen“.
- **„Ablehnen“**: Das Mitglied bekommt Bescheid.
- **„Später“**: Die Anfrage wartet unter „Aufträge“ → „Neue Anfragen“.

Das Mitglied sieht im Warenkorb jederzeit den Stand: angenommen, abgelehnt oder unterwegs.

---

## Bankfach aufräumen

1. Gildenbank öffnen und das Fach anklicken, das du aufräumen willst.
2. In Banklord unter **„Aufträge“** auf **„Fach aufräumen“** klicken.
3. Banklord sagt vorher, wie viel es verschiebt und wie lange es dauert. Mit **„Ja“** bestätigen.

Halbe Stapel werden zusammengelegt, danach wird nach Art, Seltenheit und Name sortiert. Es wird **nichts entnommen**. Ein zweiter Klick hält an, ebenso Fachwechsel oder Schließen der Bank. Dein Gildenrang braucht Rechte für das Fach.

> **Nicht sicher, was eine Seite macht?** Auf der Website oben **„❓ Hilfe“** oder im Spiel das **„?“** anklicken. Admins und Bankverwalter sehen unter „Gildenbank“ außerdem **„Erste Schritte“**, bis alles eingerichtet ist.

---

## Mehrere Bankverwalter

Mehrere Verwalter können gleichzeitig arbeiten. **Eine Bestellung wird nie doppelt entnommen oder verschickt**, weil sich die Addons im Gilden-Addon-Kanal absprechen:

1. **Reservieren:** Bevor entnommen oder ein Brief vorbereitet wird, kündigt dein Addon die Bestellung als „reserviert“ an und wartet 3 Sekunden auf Einspruch.
2. **Gleichzeitiger Zugriff:** Alle Addons entscheiden nach derselben Regel. Eine bestehende Reservierung gewinnt immer, sonst die frühere Uhrzeit (Serverzeit), bei Gleichstand der alphabetisch erste Name. Der andere sieht **„in Arbeit bei <Name>“** und einen gesperrten Knopf.
3. **Verloren?** Hattest du schon einen Brief vorbereitet, wird er geleert, und du wirst gebeten, die Gegenstände zurückzulegen.
4. **Nach dem Versand** meldet dein Addon „versendet“. Jedes Banklord in der Gilde merkt sich das 30 Tage und erzählt es Verwaltern, die sich später einloggen. Wer vorher offline war, kann die Bestellung deshalb nicht noch einmal schicken.
5. **Freigabe:** Fehlen Gegenstände, wird die Reservierung sofort freigegeben. Eine Reservierung ohne Versand verfällt nach 6 Stunden.

**Was du beachten solltest:**

- Die Absprache braucht, dass die Addons sich hören. War beim Versand niemand mit Banklord online, schützt zusätzlich die Website: Nach dem nächsten Hochladen und `/reload` verschwindet die Bestellung aus allen Listen.
- Wer Gegenstände **von Hand** ohne die Banklord-Knöpfe verschickt, umgeht die Absprache. Dann die Bestellung auf der Website als ausgegeben markieren.

## Neue Mitglieder bestätigen

Du musst nichts tun. Wenn du online bist und ein Mitglied mit frisch installiertem Banklord einloggt:

1. Dein Addon prüft den Namen gegen die **echte Gildenliste** (der Absender einer Addon-Nachricht wird von Blizzards Server gesetzt und kann nicht gefälscht werden).
2. Es antwortet dem Mitglied mit der Website-Adresse deiner Gilde und merkt sich die Bestätigung.
3. Es erscheint ein Fenster **„… wurde für Banklord bestätigt. Jetzt an die Website übertragen?“** – **„Jetzt übertragen“** klicken (oder später `/reload`). Dein Companion lädt die Bestätigung hoch. Die Website nimmt sie nur von Bankverwaltern, Offizieren und Admins an.
4. Das Mitglied klickt im Companion auf „Verbinden“ und ist freigeschaltet.

Mehr zum Ablauf und warum er sicher ist: [Sicherheit](sicherheit.md#freischaltung-im-spiel).

## Eigene Gilde anlegen

Deine Gilde nutzt Banklord noch nicht? Schritt für Schritt mit Bildern: **[Anleitung für Gildenleiter](gildenleiter.md)**.

Kurz:

1. Noch kein Konto? Auf der Startseite den Reiter **„Gilde anmelden“** wählen und das Formular ausfüllen. Hast du schon ein Konto: **Mehr → Konto & Gilden → „Eigene Gilde anlegen“**.
2. **Inventur → „Verbindungscode erzeugen“**, Code im **Banklord Companion** einfügen (bei einer weiteren Gilde unter „Weitere Gilden auf diesem PC“).
3. Im Spiel die **Gildenbank öffnen** und `/reload`.
4. Auf der Website unter **Inventur** den ersten Scan prüfen und **„Bestand übernehmen“**.

Wie viele Gilden ein Konto anlegen darf, legt der Betreiber der Website fest. Gibt es die Gilde schon, bitte einen ihrer Admins um eine Einladung.

## Auf der Website

Unter **Aufträge** siehst du alle Bestellungen mit Status, dringende zuerst.

![Aufträge auf der Website](assets/website-auftraege.webp)

Im Spiel steht dieselbe Liste unter **Aufträge** – mit den drei Schritten oben, „Versenden“ und „Ablehnen“ je Bestellung:

![Aufträge im Spiel](assets/ingame-auftraege.webp)

Unter **Mitglieder** lädst du neue Mitglieder ein und vergibst Rollen.

![Mitglieder und Rollen auf der Website](assets/website-mitglieder.webp)

| Bereich | Wofür |
|---|---|
| **Aufträge** | Alle Bestellungen prüfen, reservieren, ausgeben oder ablehnen |
| **Inventur** | Letzte Scans der Gildenbank, Abgleich mit dem Bestand |
| **Nachkauf** | Was fehlt oder knapp ist |
| **Mitglieder** | Rollen vergeben, Einladungen erstellen, Zugänge sperren (Admins) |
| **Protokoll** | Wer hat wann was getan |
| **Einstellungen** | Spielversion, Discord, PCs der Gilde (Admins) |

![Protokoll auf der Website: wer hat wann was getan](assets/website-protokoll.webp)

## Kassenbuch, Bankwert und Discord

- **Kassenbuch** (Website → Verwaltung → Kassenbuch): Jedes Mal, wenn du die Gildenbank öffnest, liest Banklord das Bankprotokoll aus – Gold und Gegenstände, wer was eingezahlt oder entnommen hat. WoW zeigt nur die letzten 25 Einträge je Fach; Banklord hebt alles auf. Nach dem nächsten `/reload` überträgt der Companion es. Filter nach Gold, Gegenständen oder Spieler, Download als CSV für Tabellen. **Im Spiel** zeigt **Aufträge → Protokoll** (oder `/bl kasse`) den Goldstand mit Münzen wie im Spiel und die letzten Einträge – sortiert in **Übersicht** (pro Spieler eingezahlt, entnommen, Saldo), **Gold** und **Gegenstände**.
- **Bestellverlauf und Protokoll im Spiel:** Im selben Fenster stehen für Bankverwalter und Offiziere zwei weitere Reiter. **Bestellverlauf** (`/bl verlauf`) zeigt die letzten 40 Bestellungen der ganzen Gilde mit Mitglied, Empfänger, Status und Gegenständen – auch ausgegebene, abgelehnte und stornierte. **Protokoll** (`/bl protokoll`) zeigt dasselbe wie die Website unter „Protokoll“: wer wann bestellt, geprüft, verschickt oder storniert hat, neue Bankscans, Beitritte und Regeländerungen. Beides kommt beim Laden über den Companion; Neueres steht auf der Website.
- **Goldstand und Bankwert:** Der Goldstand der Gildenbank wird beim Öffnen mitgenommen. Hast du **TSM** oder **Auctionator** installiert, nimmt Banklord den Marktpreis jedes Gegenstands mit. Die Website zeigt dann den geschätzten Wert der ganzen Bank und pro Gegenstand.
- **Discord** (Website → Einstellungen, nur Administratoren): Webhook-URL eines Kanals einfügen und wählen, was gemeldet wird – neue Bestellungen, Freigabe nötig, verschickt, unter Mindestbestand. Mit „Testnachricht“ prüfen.

  ![Einstellungen der Gilde mit Discord-Benachrichtigungen](assets/website-einstellungen.webp)

- **Dringende Bestellungen** sind in Aufträgen mit **„Dringend“** markiert, im Spiel mit einem roten **!** vor der Nummer und stehen oben.

![Kassenbuch auf der Website mit Goldstand, Bankwert und Beiträgen pro Spieler](assets/website-kassenbuch.webp)

### Was wird am meisten gebraucht?

Im **Kassenbuch** zeigt „Am meisten gebraucht“, was die Gilde entnimmt und wie lange der Vorrat noch reicht. Fehlt etwas, klicke unter **Nachkauf** auf **„Als Gesuch“**: Dann sieht die ganze Gilde, was die Bank braucht.

![„Am meisten gebraucht“ mit der Angabe, wie lange der Vorrat reicht](assets/website-verbrauch.webp)

## Zusammen mit anderen Addons

Banklord nutzt die Spiel-API direkt und nicht die Blizzard-Fenster. Deshalb funktioniert es auch mit Addons, die die Gildenbank als ein großes Fach anzeigen, oder mit Postfach-Addons. Erscheint das Banklord-Fenster an einer ungünstigen Stelle, einfach verschieben.

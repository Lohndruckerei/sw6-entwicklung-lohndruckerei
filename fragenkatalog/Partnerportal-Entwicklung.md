# Partnerportal-Entwicklung – offene Fragen und Freigaben

**Stand (08.12.2026, abends):** `main` d1ee6a1 (Stufe 4a/4b Benutzer & Rechte **fertig**, Backend und Frontend, von dir im Browser getestet; Vertrag 0.10 Liefertermin freigegeben), gepusht: **ja** · Hauptordner frei: ja (sauber auf `main`) · Kern-Sitzung 3e Liefertermin arbeitet · Sitzungen Kern 4a/4b und Frontend 4a/4b fertig, zum Archivieren.

## Erledigt (Runde 3)
- **pp-kpi:** Die Kennzahl „Wartet auf Sie“ zählt jetzt Positionen (104e12c, 192 Tests grün). Im Shop zeigen Kennzahl und Liste beide 3.
- **pp-merge:** Im Browser durchgeklickt (Chrome, selbst angemeldet), alles grün:
  - Block auf der Bestellbestätigung: neue Kommission direkt im Checkout angelegt, Referenz eingegeben, eine Position auf eine andere Kommission gesetzt, Absender gewählt, PDF hochgeladen. Jeweils „Gespeichert“; nach dem Neuladen ist alles noch da.
  - **Bestellung 10323** im Browser bestellt: In der Bestellung stehen Referenz `BT-0312`, Kommission, die Kommission der Position, der Absender und der Lieferschein.
  - Im Portal zeigt das Auftragsdetail Kommission, Positions-Kommission, Absender, Lieferschein und „Neutraler Versand: ja“. Die Seiten Kommissionen, Freigaben und Übersicht laden. Keine Fehler in der Konsole.
  - Danach Merge nach `main` (c209203) und Push.
- **pp-routen:** Für Stufe 2 bleibt es bei den Portal-Routen; Probas Routen kommen ab Stufe 3. So steht es auch in der CLAUDE.md.
- **pp-8:** Branches nach Schema umbenannt, alte gelöscht (siehe Stand).

## Erledigt (Runde 4)
- **d-pp-admin:** Du hast die Administration von Stufe 2 angesehen, ohne Änderungswünsche.
- **pp-klein:** a), in Stufe 3 glätten (siehe unten).
- **Proba Q49:** a) mit deiner Ergänzung. In Vertrag 0.5 eingetragen (`main` 33c7a23, gepusht).

## Erledigt (Testbericht 04.12.2026, test-verteilen a)
Im Shop als Kunde 10008 geprüft (937c8b1, 196 Tests grün):
- **F10:** „Zahlung offen“ steht nur noch bei offener Vorkasse in „Wartet auf Sie“, einmal je Auftrag. 10303 (auf Rechnung) steht nicht mehr drin. Die Kennzahl zeigt jetzt 1 (nur 10008, Vorkasse offen).
- **F8:** Fällt Shopwares Lieferdatum auf einen Nicht-Arbeitstag, gilt der nächste Arbeitstag. 10310 und 10323 zeigen jetzt Mo., 07.12.
- **F11:** Link „Partnerportal“ in der Konto-Seitenleiste und im Konto-Menü im Kopf (für angemeldete Kunden, nicht für Gäste).
- **Annahmeschluss:** Ist Mensura da, kommen Uhrzeit, Arbeitstage und Feiertage von Mensura; die Übersicht zeigt jetzt 11:30. Ohne Mensura gilt die eigene Einstellung (Standard 11:30). Der Hilfetext weist darauf hin. Damit ist der Punkt aus „Für Stufe 3“ erledigt.

## Erledigt (pp-f9, Runde 12)
- **pp-f9:** a) mit deiner Anmerkung: keine Umsatzstatistiken im Portal, die Rechnungsübersicht bleibt.
  - Backend (`main` 038899d, 197 Tests grün, im Shop geprüft): Die Kachel „Umsatz …“ in der Übersicht fällt weg, ebenso der Umsatz je Kommission (Spalte in der Liste, Kennzahl im Detail). Das Frontend blendet beides schon aus, wenn die Daten fehlen.
  - Frontend (383625a) und Kern (2cb9177), zusammen in `main` a811a45, im Shop geprüft: Das Umsatz-Diagramm samt Jahresauswahl auf „Rechnungen“ ist weg; die Belegliste bleibt. Die Umsatz-Route liefert 404, im Vertrag steht 7.3 als entfallen.
  - Die Administration zeigt den Umsatz je Kommission weiter, nur für Mitarbeiter, nicht für Kunden.
  - Ich habe auch den Umsatz je Kommission entfernt, weil er unter „Umsatzstatistik“ fällt. Wenn du ihn behalten willst, sag Bescheid.

## Erledigt (Runde 18)
- **pp-s3:** b) Ich habe nur den Plan und den Vertrag geschrieben: `docs/stufe-3-plan.md` und `docs/store-api.md` 0.6 (Entwurf 11.3–11.6), auf `main` ce08441, gepusht. Programmiert wird erst, wenn du den Plan freigibst.

## Erledigt (Runde 20)
- **pp-s3-0 bis -6** eingearbeitet: Plan freigegeben, Stufe 3 = 3a (abgestimmte Punkte), 3d (Schnellbestellung mit Zeilen „wie Bestellung Nr. … Pos. …“), 3e (Liefertermin, wartet auf Vectura), 3f (Mensura `repeatOf`, nach N5). Endkundenpreise und Angebote sind ein eigener, späterer Schritt „Endkunden“; dafür gelten die Antworten pp-s3-1 a), -2 a), -3 b), -4 b) (Preisbindung dann mit Mensura abstimmen). Plan und Vertrag auf `main` dae8a55.
- Ich beginne mit **3a**: Für Kern und Frontend liegen je eine Karte für eine neue Sitzung bereit.

## Erledigt (Stufe 3a, 06.12.2026)
- **3a ist fertig und steht in `main` f75ef92** (mit dem Nachzügler aa418af). Kern und Frontend wurden über `test/stufe-3` zusammengeführt. Alle 209 Tests sind grün. Im Shop mit Kunde 10008 geprüft:
  - Stand aus Ordo in der Auftragsliste und je Position, mit Verlauf (z. B. „Rastern/Vorstufe“, „Im Druck“, „Versendet“)
  - Nachbestellen mit der Wahl „Dieselben Druckdaten“ / „Neue Daten“; ein ungültiger Wert wird abgelehnt, die Wahl landet am Warenkorb
  - Checkout-Block in der Checkout-Spalte, die Verpackung steht nicht mehr in seiner Positionsliste

  Die neue Darstellung der Portal-Seiten habe ich nicht im Browser angesehen. Die Frontend-Sitzung hat sie mit Testdaten geprüft.
- Vermerkt, ohne Frage:
  - `delivery_note.changed` ist gebaut, wird aber nie ausgelöst. Im Portal kann man den eigenen Lieferschein nach der Bestellung nicht mehr ersetzen.
  - Bei „Neue Daten“ gibt es im Portal noch keinen Upload, nur den Hinweis „nach der Bestellung hochladen“.
  - Der Hinweis zu übernommenen Druckdaten liest Probas Tabelle `ld_proba_artwork` direkt und lose: Fehlt Proba oder die Tabelle, bleibt er leer. Grund: Probas Kundensicht lässt nur den Besteller selbst zu, keine Kollegen im Firmenkonto.

## Erledigt (Runde 22)
- **pp-s3-7 b):** Der Kundenlieferschein lässt sich im Portal nach der Bestellung nicht ersetzen. Das Portal löst das Ereignis deshalb nicht aus. So steht es jetzt in Plan und Vertrag (`main` 7419f6d).
- **pp-s3-8 a):** Teil 3g ist fertig und in `main` 5dfd1ae (Frontend 91eec2e, Vertrag 11.7, mit Proba abgestimmt), gepusht.
  - Das Auftragsdetail zeigt je Position den Druckdaten-Stand und einen Knopf „Druckdaten hochladen“ bzw. „Datentausch anfragen“.
  - Im Shop geprüft: Probas Konto-Routen antworten dem Portal-Kunden, und die Upload-Kette läuft bis zur Schnellprüfung.
  - Nicht geprüft: Angehängt habe ich nichts, damit Auftrag 10303 unverändert bleibt, und den Dialog selbst habe ich nicht im Browser angesehen.

## Erledigt (Runde 23)
- **pp-next c):** Pause für deinen eigenen Test. Ich schreibe noch keinen Plan für Stufe 4 oder „Endkunden“.
- **Unveränderter Nachdruck (deine Anmerkung zu Mensura N3):** Vieles deckt das Portal schon ab:
  - Auswahl aus früheren Positionen
  - Eingabe von Bestellnummer und Position in der Schnellbestellung
  - Wahl „dieselben Druckdaten“; Proba übernimmt die Datei unter der neuen Nummer
  - Anzeige der Einstellungen

  Was fehlt, steht im Plan als Teil 3h (`main` 2cadcb4):
  - Eingabe als „270001 - 1“ in einem Feld
  - Bestellnummer und Position an jedem Eintrag
  - Datei und Vorschau vor dem Nachbestellen

  „Gleiche Einstellungen wie …“ mit neuen Daten gehört in Mensuras Konfigurator. Die Abstimmung mit Mensura läuft.
- **Eigener Blick in den Browser:** Dafür müsste ich mich im Portal mit dem Passwort des Testkunden anmelden. Das darf ich nicht selbst eintippen. Siehe „Direkt bei dir“.

## Erledigt (Nachtauftrag Aufräumen, 06./07.12.2026)
Prüfung auf Fehler, Überflüssiges und Tempo, Merge über `test/stufe-3` nach `main` (0fac1d3), 229 Tests grün, Assets und Cache erneuert.
- **Fehler:** keine echten Fehler gefunden. Im Log stehen nur abgewiesene Eingaben aus meinen eigenen Tests und ein alter Klassenfehler vom 02.12. (Umbau, längst behoben). Rechte je Firmenkonto werden überall serverseitig geprüft.
- **Aufgeräumt im Kern (d39e532):**
  - Die Sammel-Nachbestellung lädt alle Bestellungen in einer Abfrage statt einzeln (neuer Test).
  - Die Schnellbestellung lädt nur noch die Positionen.
  - Die Übersicht sortiert abgeschlossene Aufträge schon in der Datenbank aus.
  - Reste der früheren Umsatz-Kennzahl entfernt; Zeitstempel einheitlich in UTC.
- **Aufgeräumt im Portal (ba6c3fc):** eine ungenutzte Hilfsfunktion, 2 Texte und alte CSS-Reste der entfernten Umsatz-Grafik entfernt.
- **Tempo:** Mit den wenigen Testaufträgen ist kein Unterschied messbar. Die VM war stark ausgelastet, alle Portal-Seiten liegen etwa beim Grundaufruf des Shops (0,3–1,1 s Minimum). Die Änderungen wirken erst bei vielen Aufträgen. Das Portal-Skript (112 KB komprimiert) lädt nur unter `/portal`.
- **Bewusst gelassen:** Doppelte Länderliste im Adress- und Absenderformular und weitere kleine Doppelungen. Das Zusammenlegen ändert Oberflächen und braucht einen Browser-Test, also später.

## Erledigt (Runde 26)
- **vec-26-1 a:** Vectura baut den Dienst `SenderProvider`. Das Portal holt den Standard-Absender künftig dort, statt Vecturas Einstellungen zu lesen. Den Vertrag habe ich gegengelesen, er passt (Vectura `contract/sender-provider` ac594ce). Der Kern baut ihn nach 3f ein, zusammen mit Vecturas `ShipmentStatusProvider`. Beim Leeren des Warenkorbs muss das Portal nichts ändern, denn es löscht nie Warenkorbpositionen. Der Fehler kam aus meinem Testskript, das ist berichtigt.
- **theme-rekla-agb a:** Das Reklamationsformular im Portal übernimmt den Fristtext aus `ENTWURF-REKLAMATIONSFRIST.md`, sobald du ihn freigibst (Plan §10).
- **theme-rechnung-fuss a, umg-26-1 a:** zur Kenntnis genommen. Vor einem Checkout im Hauptordner prüfe ich `docker/sw --status`.

## Erledigt (Runde 24)
- **pp-n3 b:** Die Nachbestellen-Liste fasst nur zusammen, wenn Produkt, Einstellungen **und** Datei gleich sind. Verschiedene Motive bleiben getrennt (Plan 3h).

## Erledigt (Runde 25)
- **pp-r1 a:** Reklamationen werden ein eigener Schritt direkt nach Stufe 3, sobald Ordos Baustein steht. Was das Portal dafür baut (Formular, Fotos, Fristhinweis, Stand, Nachreichen), steht im Plan, Abschnitt 10. Ordos Vertrag 1.10 steht noch aus.
- **Auswertungen:** vorgemerkt im Plan, Abschnitt 11. Das Portal speichert seine Daten so, dass sie sich später auswerten lassen.

## Browser-Prüfung (06.12.2026, Kunde 10008, nach deiner Anmeldung)
| Bereich | Ergebnis |
|---|---|
| Auftragsliste, Stand je Position | gut sichtbar (z. B. „Rastern/Vorstufe“, „Im Druck“, „Komplett versendet“) |
| Auftragsdetail | Stand mit Text und „seit“, Einstellungen, Druckdaten mit Datei; Upload-Dialog mit Sollwerten und Hinweis „Freigabe verfällt“ (nichts hochgeladen) |
| Nachbestellen-Dialog | **Fehler:** Das Mengenfeld überdeckt die Umschaltung „Dieselben Druckdaten / Neue Daten“ |
| Schnellbestellung | Preise, Fehler je Zeile und der Konfigurator-Link passen. **Fehler:** Kommen ein fester Artikel und eine Zeile „wie Bestellung“ zusammen in den Warenkorb, landet nur der feste Artikel. Allein klappt die Zeile „wie Bestellung“. „10303 - 1“ in einem Feld wird nicht erkannt (bekannte Lücke 3h). |
| Checkout-Block | sitzt richtig in der Checkout-Spalte, erscheint aber erst nach etwa 10 Sekunden |
| Warenkorb (Proba) | Eine Nachbestellung mit „Dieselben Druckdaten“ fragt trotzdem „Wie kommen Ihre Druckdaten zu uns?“ (Pflichtfeld). Ich habe das an Proba gemeldet. |
| Handy-Ansicht | nicht geprüft: Chrome ließ sich nicht verkleinern, und Themes Werkzeug passt nicht zur Portal-App |

Den Warenkorb habe ich danach wieder geleert; bestellt wurde nichts.

## Nachgeprüft im Browser (06.12.2026, `main` e026ae8)
Die Frontend-Sitzung hat geliefert (01fdbc5). Ich habe im Browser nachgeprüft:
- **Nachbestellen-Dialog:** Die Umschaltung steht frei. Bei „Dieselben Druckdaten“ zeigt der Dialog die alte Datei mit Version und „Vorschau“.
- **Schnellbestellung:** Fester Artikel und „wie Bestellung“ landen jetzt zusammen im Warenkorb. „10303 - 1“ in einem Feld wird erkannt.
- **Offen:**
  - ~~Bei Proba fehlt noch der Hinweis im Warenkorb~~ Erledigt mit Proba 0.8.4, nachgeprüft: In der Kasse steht an der Position „Druckdaten aus Bestellung 10303 werden übernommen (Datei)“. Die Pflichtfrage zu den Druckdaten erscheint nicht mehr. Der Bestellknopf ist beim Testkunden 10008 nur gesperrt, weil seine Rechnungsadresse unvollständig ist (Shopware). Proba sperrt nicht.
  - Die Nummer „Best.-Nr. - Pos.“ an jedem Eintrag im Bereich Nachbestellen braucht den Kern und wartet auf pp-n3.
  - Der Teil 3f (`repeatOf`) liegt als Karte bereit.

Den Warenkorb habe ich wieder geleert.

## Erledigt (Runde 27)
- **mensura-m27-1 a:** Mensura meldet nicht angebotene Optionen künftig als Hinweis `option.replaced`. Das Portal zeigt ihn an der Position an, sobald Mensura gemerged hat (Plan 3f).
- **theme-rekla-text b:** Der Fristtext kommt erst nach der rechtlichen Prüfung ins Portal-Formular (Plan §10).

## Erledigt (Runde 28)
- **pp-28-1 b:** Das Reklamationsformular zeigt den Fristtext gleich, wie bei Ordo, mit dem Link auf die FAQ. Ändert die rechtliche Prüfung etwas, ziehe ich nach (Plan §10).
- **d-pp-3f:** Du hast die Karte in der Sitzung gestartet. Kern 3f ist fertig (`kern/stufe-3f` d8fdddc, 245 Tests grün). Das Frontend zu 3f hat eine eigene Karte.

## Fragen an dich (Runde 29)
Keine. Mensura stellt den Wunsch nach Hinweisen im Warenkorb selbst (M29-1).

## Direkt bei dir (Runde 29)
- Karte „Partnerportal Frontend: Stufe 3f Hinweise und Pos.“ in der Sitzung Partnerportal-Entwicklung anklicken. Der Branch `frontend/stufe-3f` ist vorbereitet. Danach teste ich 3f im Shop.

## Fragen an dich (Runde 30)
- **pp-30-1 Schnittstellen-Vertrag 0.7 für das Nachbestellen freigeben?**
  - **Worum es geht:** Der „Vertrag“ (`docs/store-api.md`) ist die schriftliche Absprache, welche Daten der Server dem Portal liefert. Für Stufe 3f kommen beim Nachbestellen neue Angaben dazu:
    - von welcher früheren Bestellposition die Nachbestellung stammt („260001 - 1“),
    - Hinweise von Mensura, etwa „die Option *Hochglanz* gibt es nicht mehr, gerechnet wurde mit *Matt*“.

    In der Nachbestellen-Liste werden verschiedene Motive nicht mehr zusammengefasst. Bestehendes ändert sich nicht, alte Aufrufe laufen weiter.
  - **Warum du entscheidest:** Nach der neuen Regel merge und pushe ich selbst, außer bei Vertragsänderungen. Ohne deine Freigabe bleibt 3f im Testbranch und kommt nicht nach `main`.
  - a) **Freigeben, sobald der Shop-Test ok ist:** Wenn das Frontend 3f fertig ist und der Test im Shop passt, kommt 3f mit Vertrag 0.7 nach `main` und wird gepusht, ohne weitere Rückfrage.
  - b) **Erst nach dem Shop-Test einzeln freigeben:** Ich zeige dir das Testergebnis, und du gibst danach frei.
  - c) **Nicht freigeben:** 3f bleibt im Testbranch.

  **Empfehlung: a).** Die Änderung ist nur eine Ergänzung, Mensura hat zugestimmt, und der Shop-Test sichert sie ab.

## Erledigt (Runde 30, direkt)
- Branches: Die 10 gemergten Branches sind lokal und auf GitHub gelöscht (deine Freigabe in der Sitzung, 07.12.2026). `test/stufe-3` bleibt bis zum Test von 3f.

## Erledigt (Runde 31)
- **pp-30-1 a:** Vertrag 0.7 ist freigegeben, sobald der Shop-Test ok ist. Danach geht 3f nach `main` und wird gepusht.
- **M29-1 a:** Mensura liefert seine Hinweise im Warenkorb. Das Portal nimmt sie dann statt der eigenen Ableitung.

## Erledigt (Runde 31, direkt)
- Karte Frontend 3f: gestartet und fertig. 3f mit Vertrag 0.7 ist in `main` cfdca04, gepusht.
- Danach auch erledigt: Vecturas Absender und Sendungsstand im Portal (`main` 16485b1). Satz im Vertrag 9.1 mit deiner Freigabe geändert (`main` d9e4185). Die drei fertigen Sitzungen sind archiviert.

## Fragen an dich (Runde 32)
### pp-32-1: Mehrere Druckdateien je Position und Dateiverlauf im Portal – jetzt bauen?
**Hintergrund:** Proba (die Druckdaten-Prüfung) kann seit gestern zwei neue Dinge:
- Zu einer Position darf der Kunde mehrere Dateien hochladen, bis zu 4 (z. B. Vorder- und Rückseite getrennt).
- Proba führt einen Verlauf aller hochgeladenen Fassungen. Zu jeder Fassung gibt es Datum, Prüfergebnis und Freigabe. Neben dem Dateinamen des Kunden steht der interne Name.

Im Portal fehlt beides noch. Dort sieht der Kunde heute nur eine Datei je Position und keinen Verlauf.

**Was die Entscheidung bewirkt:** Zum Bauen muss die Beschreibung der Portal-Schnittstelle (der „Vertrag“ zwischen Server und Portal-Oberfläche) auf Version 0.8 erweitert werden. Bestehendes bricht dabei nicht, es kommen nur Felder dazu. Gebaut wird dann in zwei Teilen nacheinander: zuerst der Server-Teil, dann die Oberfläche.

**Optionen:**
- **a) Jetzt bauen.** Ich schreibe den Vertrag 0.8 als Entwurf und lege ihn dir zur Freigabe vor. Danach baut die Kern-Sitzung, dann die Frontend-Sitzung, mit Shop-Test. Die Kunden sehen beides im Portal in etwa ein bis zwei Tagen.
- **b) Warten, bis Probas eigene Seite im Kundenkonto es auch kann.** Dann sieht es überall gleich aus, aber im Portal kommt es später. Dafür sind keine Vorarbeiten nötig.
- **c) Zurückstellen bis nach Stufe 3.** Das Portal bleibt bei einer Datei je Position. Lädt ein Kunde mehrere Dateien bei Proba hoch, zeigt das Portal nur die erste.

**Empfehlung:** a). Proba ist fertig und getestet, und Probas Kundenkonto-Seite ist für das Portal keine Voraussetzung.

**Antwort (08.12.2026): a)** Der Vertrag 0.8 kommt als Entwurf, den du direkt in der Sitzung freigibst. Erst danach wird gebaut.

## Direkt bei dir (Runde 32)
- Optional: im Portal (http://ld-dev.lan/portal) unter „Nachbestellen“ kurz anschauen, ob die neue Spalte „Best.-Nr. - Pos.“ und die Hinweise im Nachbestellen-Dialog gut lesbar sind. Über die Schnittstelle ist alles getestet, im Browser hat es noch niemand angesehen. **Abgehakt (08.12.2026).**

## Erledigt (Runde 32)
- pp-32-1 a: Vertrag 0.8 von dir freigegeben, mehrere Druckdateien je Position und Dateiverlauf gebaut, im Browser von dir getestet. In `main` c695310, gepusht. Zwei Korrekturen am Vertrag hast du freigegeben: `ARTWORK_NOT_REQUIRED` gilt nur im Warenkorb, `proofUrl` ist der volle Pfad.
- Vectura-Absender und -Sendungsstand im Portal (`main` 16485b1), Vertrag 9.1 angepasst (d9e4185).
- Fertige Sitzungen archiviert. Gerade ist keine Bereichssitzung offen.

## Fragen an dich (Runde 33)
Keine. Die offenen Teile von Stufe 3 warten auf andere Plugins: 3e Liefertermin auf Vecturas „Termine“, Reklamationen auf Ordos Baustein.

## Erledigt (seit Runde 33)
- Endkundenpreise (3b) auf deinen Wunsch hinten angestellt.
- Stufe 4 geplant (`docs/stufe-4-plan.md`), deine Entscheidungen: eigenes Kundenkonto je Mitarbeiter, Einladung per Mail, alle Aufträge der Firma sichtbar, Bestelllimits später. Vertrag 0.9 von dir freigegeben.
- **Stufe 4a/4b Backend gebaut und im Shop getestet**, in `main` 9310508, gepusht: Mitarbeiter einladen (Mail mit Link, Passwort selbst setzen), Rollen, sperren, entfernen; alle Aufträge der Firma mit „bestellt von“; gemeinsames Adressbuch. Ein Fehler beim Test (Ablaufzeit in der Mail in UTC) ist behoben.
- Vectura „Termine“ ist fertig (v0.19.0); damit kann der Liefertermin (3e) gebaut werden. Im Plan vermerkt (0d35474).
- Du-Regel der Administration geprüft: im Partnerportal nichts umzustellen.

## Fragen an dich (Runde 34)
### pp-34-1: Was kommt nach der Benutzerverwaltung als Nächstes?
**Hintergrund:** Gerade entsteht die Oberfläche der Benutzerverwaltung (Stufe 4a/4b). Danach sind drei größere Teile baubereit, weil die anderen Plugins fertig sind:
- **Liefertermin (3e):** Der Kunde gibt einen Montage- oder Wunschtag ein und sieht, bis wann er bestellen und Druckdaten liefern muss. Vectura rechnet das (seit heute fertig).
- **Reklamationen:** Der Kunde meldet im Portal einen Schaden mit Fotos und verfolgt den Stand. Ordo führt die Reklamation (seit heute fertig und getestet).
- **Kollegen laden Druckdaten hoch (4c):** Mitarbeiter dürfen auch bei Bestellungen von Kollegen Dateien hochladen und freigeben. Dafür muss Proba noch etwas ergänzen.

Für jeden Teil schreibe ich zuerst die Beschreibung der Schnittstelle (den „Vertrag“), die du freigibst; dann bauen Server und Oberfläche nacheinander. Gleichzeitig geht nur ein Teil, damit die VM nicht überlastet wird.

**Optionen:**
- **a) Zuerst Liefertermin, dann Reklamationen.** Der Liefertermin ist der kleinere Teil und schließt Stufe 3 ab. Reklamationen folgen ein bis zwei Tage später.
- **b) Zuerst Reklamationen, dann Liefertermin.** Kunden können früher reklamieren; Stufe 3 bleibt länger offen.
- **c) Zuerst 4c (Kollegen-Uploads).** Rundet die Benutzerverwaltung ab, braucht aber erst Probas Ergänzung und wartet deshalb länger.

**Empfehlung:** a). Klein, sofort baubar, und die Vertragsentwürfe für Reklamationen kann ich währenddessen schon schreiben.

**Antwort (08.12.2026): a)** Vertrag 0.10 (Entwurf, 11.11 Liefertermin) liegt auf `main` 61323b5, von dir freigegeben (`main` 5548734). Die Kern-Sitzung 3e startet, sobald das Frontend 4a/4b fertig ist.

### pp-34-2: Gesperrter Mitarbeiter – Satz im Vertrag anpassen?
**Hintergrund:** Sperrt der Inhaber einen Mitarbeiter, während dieser gerade im Portal angemeldet ist, meldet Shopware ihn selbst sofort ab. Das Portal bekommt deshalb „nicht angemeldet“ statt der geplanten Meldung „gesperrt“. Für den Mitarbeiter ist das Ergebnis gleich: Er landet auf der Anmeldeseite und kann sich nicht mehr anmelden.

**Was die Entscheidung bewirkt:** Der Vertrag beschreibt heute die Meldung „gesperrt“. Er sollte zum tatsächlichen Verhalten passen.

**Optionen:**
- **a) Vertragssatz anpassen** (kleine Änderung, kein Umbau): „Gesperrte Benutzer werden von Shopware abgemeldet; das Portal führt zur Anmeldung.“
- **b) So bauen, dass doch „gesperrt“ erscheint.** Dafür müsste das Portal Shopwares Abmeldung umgehen; mehr Aufwand, kaum Nutzen.
- **c) Nichts tun.** Der Vertrag stimmt dann an dieser Stelle nicht.

**Empfehlung:** a).

**Antwort (08.12.2026): a)** Vertragssatz angepasst (`main` dc033ef, gepusht).

## Direkt bei dir (Runde 34)
- **Erledigt (08.12.2026), gestartet.** ~~Frontend-Sitzung Stufe 4a/4b starten:~~ Die App ließ heute keine weitere Sitzung zu. Entweder sagst du mir in der Sitzung „Partnerportal-Entwicklung“ „erneut versuchen“, oder du startest sie selbst im Ordner `sw6-partnerportal/.claude/worktrees/frontend`; der Auftrag zum Einfügen liegt bereit (ich nenne dir den Pfad).
- Die fertige Sitzung „Partnerportal Kern: Stufe 4a/4b Benutzer & Rechte“ archivieren.

## Für Stufe 3 vorgemerkt
- Checkout-Block: Breite an die Checkout-Spalte angleichen und Zuschläge (z. B. Vecturas Verpackung) in der Positionsliste ausblenden.
- Nachbestellen: je Position fragen „dieselben Druckdaten“ (`reuse`) oder „neue Daten“ (`new`), Ereignis `reorder.placed`. An der neuen Position zeigt das Portal die übernommene Datei mit ihrem Namen. Text: „Nachbestellung: Druckdaten aus Bestellung … übernommen“. Quelle ist Probas Store-API 0.7.2 (`item.reuse`, `currentFile.source = reorder`; Vertrag Proba-`main` 0a1e9ca, in Proba gebaut 7838d9f; im Vertrag 0.5 eingetragen, gepusht).
- Mensura N3 „Einstellungen wie Best.-Nr.“ (Mensura-`main` bad37a6, INTEGRATION.md Abschnitt 1, Zeitplan nach N5): Beim Nachbestellen setzt das Portal in Mensuras `configuration` den Wert `repeatOf = {lineItemId, source: "reorder", filesReused}`. `filesReused` gilt je Position (= Wahl „dieselben Druckdaten“). Bei `reorder-items` verweist es auf die jüngste Position der Gruppe. Die Bestellnummer setzt Mensura, die Prüfung macht Mensura.
- Stand je Position aus Ordos Statuskatalog anzeigen (Vertrag 0.5, 11.1), gut sichtbar.

## Vorgemerkt (keine Frage)
- **Reklamationen, Status vom Hersteller (Ordo F29 a, 06.12.2026):** Das Portal zeigt Ordos Status `supplier_notified` und `supplier_decided` nicht einzeln, sondern als „in Prüfung“. So erfahren deine Kunden nicht, dass ein Hersteller beteiligt ist. Die Kommentare der Lohndruckerei sieht der Kunde. Wenn du die Herstellerschritte doch zeigen willst, sag es; das ist nur eine Anzeige-Einstellung.
- **Shopware-Demo gelöscht (04.12.2026, Umgebung LD-DEV, umg-demo a):** Geprüft mit Kunde 10008. Auftragsliste (6 Aufträge), Detail von 10310 und Übersicht laden ohne Fehler; Bezeichnungen und Preise sind da. Die Demo-Positionen sind jetzt nicht mehr nachbestellbar (beabsichtigt). Nachbestellbar bleibt nur der Mensura-Artikel aus 10303. Für die Nachbestell-Tests in Stufe 3 neue Bestellungen mit Sortiment-Artikeln (SW10…) anlegen.
- **Testkunden in „Gewerbe“ (04.12.2026, Umgebung LD-DEV, umg-testkunden a):** Ich habe es im Shop geprüft, alles verhält sich wie vorgesehen. Am Code ist nichts zu ändern.
  - Der Portal-Testkunde 10008 ist „Wiederverkäufer“ geblieben und sieht weiter alle Bereiche. An ihm hängen die Tests aus Stufe 2.
  - Die Kunden 10278 (Probe-Kunde) und 10288 (dein Konto) sind jetzt Gewerbe statt „sonstige“. Gewerbekunden haben laut Vorgabe keine Kommissionen und keinen Absender, dafür neu den Bereich Freigaben. Sie sehen jetzt: Übersicht, Aufträge, Freigaben, Nachbestellen, Adressen, Rechnungen.
  - Im Checkout-Block fehlen bei diesen beiden Kunden deshalb Kommission und Absender. Kommission, Absender und Lieferschein der Testbestellung 10277 sind gespeichert, im Portal aber nicht mehr zu sehen.
  - Wer Kommissionen und Absender im Shop testet, nimmt den Kunden 10008.
- **Stand je Position (Ordo E25):** Vorschlag an Ordo-Entwicklung geschickt (03.12.2026), nur Abstimmung, nichts gebaut.
  - Ereignisse des Portals: `commission.changed` und `reorder.placed` ab Stufe 2; `delivery_note.changed` und `question.answered` ab Stufe 3. Freigaben und Druckdaten meldet Proba, nicht das Portal doppelt.
  - Lesen: Ordo-Dienst `PositionStandProvider` (Batch und Verlauf, nur sichtbare Stände, semantische Farb- und Icon-Schlüssel), gezeigt über die Portal-Store-API (Entwurf 0.5).
  - Ohne Ordo bleibt der heutige Status.
  - Ordo hat zugestimmt (eine Ereignisklasse; Stand je Position, dazu ein abgeleiteter Stand je Bestellung von Ordo; `ordo.position.stage_changed` für Stufe 4). Der Vertrag 0.5 (Entwurf: 11.1 Stand, 11.2 Ereignisse) liegt auf `main` 5805e81, gepusht. Er verweist auf Ordo-`main` 4b2e8d2 (Statuskatalog, dort gepusht). `reorder.placed`: Proba hat zugestimmt. Neu ist `data.artwork` mit der Wahl des Kunden je Position (`reuse` = dieselben Druckdaten, `new` = neue Daten). Dafür braucht das Portal beim Nachbestellen eine Abfrage, die kommt im Frontend in Stufe 3. Q49 ist entschieden.

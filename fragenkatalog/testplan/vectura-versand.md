## Ablauf Versand (Vectura), zugeliefert von Vectura-Entwicklung am 2026-12-09

Vectura rechnet **Versandkosten, Verpackungszuschlag und Liefertermin** und verwaltet die **Sendungen**. Die Versandart
(Standard, Express, Abholung) wählt der Kunde im Warenkorb. Eine Sendung entsteht auf drei Wegen: durch „Versand fertig“
in Opus (interne Produktion), durch die Versandmeldung eines Lieferanten (Comdatek, über Ordo bzw. LieferLotse) oder von
Hand in der Administration. Bei **Abholung** gibt es keine Sendung, sondern die Mail „Abholbereit“.
Arbeitsplatz: Bestellung öffnen → Karte **„Sendungen“** (Administration → Bestellungen → Bestellung). Dort stehen die
Sendungen mit Sendungsnummer, Menge je Position („Best.-Nr. - Pos.“) und Verfolgungslink, dazu die Knöpfe
„Sendung von Hand anlegen“ und „Versandart umstellen“. Vorher steht dort „Noch keine Sendung“.

**Testbestellungen** (Umgebung legt sie um den 14.12. an, als Kunde mit de-DE, Vorkasse; Ordo markiert sie als bezahlt,
Proba gibt frei). Es sind dieselben wie in den Abläufen von Ordo und Opus, dazu eine neue:
- **A**: Position vom Lieferanten Comdatek (Ordo, Schritt 11).
- **B**: interne Position, Versand (Opus, Schritt 9, „Versand fertig“).
- **D**: interne Position, **Menge 3**, Versand (Opus, Schritt 10, Teilversand).
- **E (neu für Vectura)**: interne Position, Menge 1, mit Druckdatei, im Warenkorb die Versandart **Abholung**. Läuft wie B
  durch Datenprüfung und Produktion bis zur Verpackung. Umgebung legt E zusammen mit A–D an.
Die Bestellungen 10006, 10004 und 260102 nicht verwenden. **Sendungsnummern immer mit „TEST-“ beginnen** (z. B. „TEST-0001“).

### A) Warenkorb: Verpackung und Versandart (Testkunde im Shop, de-DE)
1. **Versandarten und Verpackung:** Eine konfigurierte Mensura-Position in den Warenkorb legen und zur Kasse gehen
   (Mengen und Material wie bei Bestellung B).
   Erwartet: Zur Auswahl stehen Standard, Express und Abholung. Zum Preis der Waren kommt je Versandgruppe eine Position
   **„Verpackung …“** (Zuschlag, nicht entfernbar), und die Versandkosten stehen netto. Preise ändern sich beim Wechsel der
   Versandart sofort. Mails und Texte im Shop stehen auf Deutsch.
2. **Abholung:** Im selben Warenkorb auf Abholung umstellen.
   Erwartet: Versand 0 €, **kein** Verpackungszuschlag, die Abholadresse steht im Warenkorb bzw. in der Bestätigung.
   (Bestellung E entsteht so.)

### B) Sendung aus der internen Produktion (Versand `test-lv`, Ansicht Verpackung in Opus)
3. **Vor dem Versand** (`test-hs`, Bestellung B, Karte „Sendungen“):
   Erwartet: „Noch keine Sendung“. Die Karte zeigt die Versandart und, falls vorhanden, die Verpackung der Bestellung.
4. **Versand fertig** (B, Ablauf Opus Schritt 9, Sendungsnummer „TEST-0001“, „Kunden benachrichtigen“ an): Danach die Karte
   in B öffnen (`test-lv`).
   Erwartet: Genau **eine** Sendung mit Herkunft **„intern“**, Sendungsnummer TEST-0001, der Position „Best.-Nr. - Pos.“ und
   der Menge. Der Verfolgungslink führt zur Seite des Versanddienstleisters (nicht anklicken, die Nummer gibt es dort nicht).
   Die Mail „Ihre Sendung zur Bestellung … ist unterwegs“ liegt im MailCatcher, auf Deutsch (der Kunde wird gesiezt).
5. **Teilversand** (D, Menge 3, Ablauf Opus Schritt 10: erst 2 Stück, dann 1): Karte in D öffnen.
   Erwartet: **Zwei** Sendungen (Menge 2 und Menge 1), beide „intern“, zwei Mails an den Kunden. Erst nach der zweiten
   steht die Position bei Ordo auf „Komplett versendet“ (Ordo, Schritt 10).
6. **Weiteres Paket** (D, zusätzlich, `test-lv`): „Sendung von Hand anlegen“ nur mit Sendungsnummer „TEST-0002“, Menge
   leer lassen.
   Erwartet: Die Sendung steht in der Karte mit „Menge unbekannt“, ohne Warnung. Die versendete Menge und der Lieferstatus
   ändern sich nicht (die Position war schon voll versendet). Die Mail an den Kunden sagt „weiteres Paket zu: …“ statt
   „n × …“.

### C) Sendung von Hand und Tracking (Versand `test-lv`, Kundenservice `test-hs`)
7. **Sendung von Hand anlegen** (A, Lieferant, wenn Umgebung die Meldung nicht auf Zuruf macht): „Sendung von Hand anlegen“
   mit Versanddienstleister DHL, Sendungsnummer „TEST-0003“, Position und Menge wählen.
   Erwartet: Die Sendung erscheint mit Herkunft „von Hand“, der Link zeigt auf den DHL-Verfolgungsdienst mit
   „TEST-0003“. Ordo zeigt die Position als „Komplett versendet“, die Mail geht an den MailCatcher.
8. **Stornieren** (nur die Sendung „TEST-0003“, danach gleich neu anlegen, damit der Stand für die Tester bleibt):
   „Stornieren“, Grund „Test Storno“.
   Erwartet: Die Sendung steht als „storniert“ mit Grund und Benutzer, die Menge ist wieder offen, Ordo setzt die Position
   zurück. Danach „Sendung von Hand anlegen“ mit „TEST-0004“.
9. **Nur lesen** (`test-hs`, Bestellung B): Karte „Sendungen“ öffnen.
   Erwartet: Sendungen und Tracking sichtbar. „Sendung von Hand anlegen“, „Versandart umstellen“ und „Stornieren“ sind
   gesperrt (Hinweis „Recht fehlt“), ein Aufruf per API lehnt der Server ab (403).

### D) Abholung (Versand `test-lv`)
10. **Abholbereit melden** (E, Opus-Versandansicht, Ablauf Opus): Statt „Versand fertig“ die Meldung „Abholbereit“ auslösen.
    Erwartet: In Vectura entsteht **keine** Sendung („Noch keine Sendung“ bleibt). Der Kunde bekommt die Mail „Ihre
    Bestellung … ist abholbereit“ mit der Abholadresse und dem Hinweis, die Bestellnummer mitzubringen (MailCatcher,
    Deutsch). Ordo zeigt die Position als abholbereit.
11. **Versandart umstellen** (`test-lv`, Karte „Sendungen“ in E, Knopf „Versandart umstellen“): Eine andere Versandart
    (Standard) wählen, die Vorschau lesen und **abbrechen**.
    Erwartet: Sofort der Trockenlauf mit „vorher → nachher“ (Versandart, Abholung ja/nein, Versandkosten, Gesamtsumme) und
    einer Warnung, dass die Abholbereit-Mail schon verschickt wurde. Es ändert sich nichts. Der Knopf „Versandart umstellen“
    bestätigt erst, wenn die Vorschau fehlerfrei da ist.

### E) Österreich mit 3 Werktagen (`test-chef`, Rolle fehlt bei den anderen, siehe unten)
12. **Terminrechner** (Administration → Versand → **Terminrechner**): Richtung „Vorwärts (ab jetzt)“, Lieferland
    **Österreich**, „Termin rechnen“. Danach dasselbe mit **Deutschland**.
    Erwartet: Für Österreich zeigt jede Produktionszeit **Frist, Versand und Zustellung**. Die Zustellung liegt bei
    Österreich **2 Werktage später** als bei Deutschland (Laufzeit AT 3 Werktage, DE 1). Beispiel bei Bestellung am Di 15.12.
    vor 11:00 mit 0,5 Arbeitstagen: Versand Di 15.12., Zustellung Deutschland Mi 16.12., Österreich Fr 18.12. Samstag und
    Sonntag zählen nicht. Für Österreich steht kein Hinweis „keine Laufzeit“ mehr.
13. **Laufzeit pflegen** (Administration → Versand → Versandquellen → „Interne Produktion“ → Reiter „Laufzeiten“): Die
    Laufzeit für Österreich zeigt 3 Werktage; auf 4 ändern, Terminrechner wiederholen, danach zurück auf 3.
    Erwartet: Die Zustellung wandert um einen Werktag und kommt nach dem Zurückstellen wieder.

### F) Reklamation „Transportschaden“ und Ersatzversand (Kundenservice `test-hs`, Versand `test-lv`, Meldung `test-chef`)
Voraussetzung: B ist versendet (Schritt 4). Umgebung bzw. `test-chef` trägt vorher am Versanddienstleister DHL die
**Schadensfrist** ein (Versand → Carrier, z. B. 7 Tage; ohne Eintrag steht „Frist nicht gepflegt“). Das Schadensformular
bleibt leer oder zeigt die öffentliche Seite des Anbieters.
14. **Reklamation anlegen** (`test-hs`, Ordo, Bestellung B): Neue Reklamation, Art **„Transportschaden“**, Menge 1.
    Erwartet: In der Karte „Sendungen“ von B steht ein Eintrag **„Transportschaden“** mit der Reklamationsnummer
    („REKLA_… - 1“), dem Versanddatum, der Frist „Schaden melden bis …“ und dem Datenblock (Empfänger, Sendungsnummer,
    Position mit Warenwert netto) zum Kopieren in das Schadensformular des Anbieters.
15. **Als gemeldet markieren** (`test-chef`, Eintrag „Transportschaden“): Aktenzeichen „TEST-SCHADEN-1“ eintragen,
    „Als gemeldet markieren“.
    Erwartet: Gemeldet am (heute), Aktenzeichen und Benutzer stehen am Eintrag. Vectura meldet das Ereignis an Ordo; die
    Reklamation zeigt danach Aktenzeichen und Datum der Meldung (genaue Anzeige: Ordo). Gemeldet wird **nichts** an den
    Anbieter, das trägt der Mitarbeiter dort von Hand ein (im Test nicht).
16. **Ersatzversand** (Opus erzeugt die Ersatzgruppe, `test-lv` meldet „Versand fertig“, Nummer „TEST-ERSATZ-1“):
    Erwartet: In der Karte „Sendungen“ von B steht eine zweite Sendung mit Kennzeichen **„Ersatz zu REKLA_… - 1“**. Sie
    berechnet **keine** Versandkosten, ändert Bestellsumme und Lieferstatus der Bestellung nicht und zählt nicht zur
    versendeten Menge. Die Mail heißt „Ersatzlieferung zur Reklamation …, Bestellung …“ (MailCatcher, Deutsch).
    Ordo ordnet die Sendung der Reklamation zu, ohne sie als Mehrmenge zu zählen.

### Reichen die Rollen? (Tabelle „Zugänge der Tester“)
Geprüft an den angelegten Rollen auf LD-DEV (09.12.). **Ändern habe ich nichts.**
| Schritt | Benutzer | Ergebnis |
|---|---|---|
| 1–2 Warenkorb (Shop) | Testkunde | kein Admin-Recht nötig |
| 3–5 Karte „Sendungen“ ansehen | `test-hs`, `test-lv` | reicht (Bestellung lesen kommt über Ordo bzw. Vectura – Versand) |
| 6, 7, 8 Sendung anlegen, stornieren | `test-lv` | reicht (`order:update` steckt in „Vectura – Versand“) |
| 9, 11 Knöpfe gesperrt bzw. Versandart umstellen | `test-hs` gesperrt, `test-lv` erlaubt | passt wie gewollt |
| 14 Schadensfall sehen | `test-hs`, `test-lv` | **fehlt:** `ld_vectura_damage_report:read` (Der Eintrag „Transportschaden“ erscheint nicht.) |
| 15 „Als gemeldet markieren“ | nur `test-chef` | **fehlt bei `test-hs` und `test-lv`:** `ld_vectura.editor` (neben `order:update`). Das Recht `editor` erlaubt aber auch, Tarife und Zonen zu ändern. Deshalb meine Empfehlung: im Test `test-chef` nehmen, die Zuordnung im Echtbetrieb später mit dem Benutzer klären. |
| 12–13 Terminrechner, Laufzeiten | `test-chef` | `test-hs`/`test-lv` kommen auf die Seite, die Verkaufskanal-Auswahl lädt aber nicht: **fehlt:** `sales_channel:read`. Kalender und Reiter „Termine“ brauchen außerdem `ld_vectura_calendar:read` und `ld_vectura_production_profile:read`. |
| 4, 5, 16 „Versand fertig“ aus Opus | `test-lv` | reicht: Opus ruft Vectura als Dienst auf, dort wird kein Vectura-Recht geprüft |
`test-sp` braucht in Vectura nichts (nur lesen), `test-gb` nur lesen. **Ursache der fehlenden Rechte:** Die Rollen wurden vor den
Erweiterungen (Schadensfälle v0.16.0, Termine v0.19.0) angelegt; die Plugin-Rolle `ld_vectura.viewer` enthält
`ld_vectura_damage_report:read`, `sales_channel:read` und die beiden Termin-Entities, die kopierten Rollen „Vectura –
Kundenservice/Produktion/Versand“ noch nicht. **Wunsch an Umgebung:** diese vier Rechte den drei Rollen ergänzen (nur lesend),
`ld_vectura.editor` nicht.

### Prüfpunkte für `docker/pruefen-ablauf.sh`
1. **Sendungen und Mengen:** Je Bestellung in `ld_vectura_shipment` (Spalten `order_id`, `status`, `origin`, `cancelled_at`,
   `line_items`): B hat genau **1** Sendung `origin = 'internal'`, `status = 'shipped'`, `cancelled_at IS NULL`; D hat **2**
   (Menge 2 und 1, zusammen 3 in `line_items`); E hat **0** Sendungen. Zur Gegenprobe steht in `order_delivery.tracking_codes`
   von B der Code „TEST-0001“.
2. **Schadensfall und Ersatz:** Für B gibt es in `ld_vectura_damage_report` einen Eintrag mit `problem_type = 'transport_damage'`,
   `reported_at` gesetzt und `carrier_reference` nicht leer (nach Schritt 15). Dazu eine zweite Sendung in `ld_vectura_shipment`
   mit `complaint_id` und `complaint_number` gesetzt, `status = 'shipped'`.
3. **Kundenmails im MailCatcher** (http://ld-dev.lan:1080, Betreff, deutsch): zu B eine Mail „Ihre Sendung zur Bestellung <Nr> ist
   unterwegs“, zu D zwei, zu E „Ihre Bestellung <Nr> ist abholbereit“, zur Ersatzsendung „Ersatzlieferung zur Reklamation …“.
   Keine Mail mit englischem Betreff („Your shipment …“) an die deutschen Testbestellungen.
Optional als 4. Punkt: `POST /store-api/ld-vectura/schedule` mit `countryIso: "AT"` liefert `zone.name = "Österreich"` und
`reachable: true`, mit einer Zustellung 2 Werktage nach der für `DE`.

### Geht im Test etwas an einen echten Versanddienstleister?
**Nein, auf LD-DEV geht nichts nach außen.** Vectura hat **keine Schnittstelle** zu GLS, DHL, DPD, UPS oder der Deutschen Post.
Es gibt weder Paketlabel (die Label-Anbindung „N6b“ ist nicht gebaut), noch Sendungsabruf, noch Schadensmeldung. Im Code
steht kein Aufruf nach außen (kein HTTP-Client, keine Postfachabfrage). Was den Test trotzdem berühren kann, und wie es
ausgeschlossen ist:
| Berührung | Stand auf LD-DEV |
|---|---|
| Sendungsnummern | nur Freitext; mit „TEST-“ beginnen lassen. Der Verfolgungslink ist nur eine Adresse und wird erst beim **Anklicken** im Browser geöffnet. Die Tester sollen ihn nicht anklicken. |
| Schadensformular des Anbieters | nur ein Link (Feld bleibt leer oder öffentliche Seite). „Als gemeldet markieren“ speichert nur in Vectura und meldet an Ordo. Das Formular beim Anbieter füllt niemand aus. |
| Kundenmails (Versand, Abholbereit, Ersatz) | `MAILER_DSN=smtp://127.0.0.1:1025`: alle Mails landen im MailCatcher des Containers (http://ld-dev.lan:1080), nichts verlässt die VM. |
| Lieferant Comdatek | Ordo legt nur die Bestelldatei im Ausgang ab, nichts geht an Comdatek; im echten Comdatek-Portal wird nichts erfasst (Ordo-Ablauf). |
Prüfung vor dem Start (Umgebung): `grep MAILER_DSN /var/www/html/.env.local` zeigt `127.0.0.1:1025`. Sollte jemand für Vectura später
Zugangsdaten eines Versanddienstleisters eintragen (erst mit N6b), muss das auf LD-DEV leer bleiben.

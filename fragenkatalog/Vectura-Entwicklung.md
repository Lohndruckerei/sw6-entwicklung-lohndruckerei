# Vectura-Entwicklung – offene Fragen und Freigaben

**Stand 06.12.2026:** `main` 395683f (v0.13.0: Lieferstatus aus Sendungen, Nachtrag-Ereignis, Sendungen an der Bestellung in der Administration; v0.12.0: Sendungen intern für Opus N6a, Mail „Abholbereit“, E-Rechnung je Steuersatz; Vertrag sendung-intern; v0.11.2: Positionszähler zählen nur Ware, gleiche Regel wie Pecunia; v0.11.1: Verpackungszuschlag in der E-Rechnung; davor v0.11.0 Testbericht F5, F7, F14), gepusht · Hauptordner frei · Comdatek-Startdaten importiert (05.12.) · offen: Häkchen „Kunden benachrichtigen“ und Sendungen an der Bestellung (arbeitsplatz)

**Runde 6 ist eingearbeitet** (LOGISTIKPAUSCHALE §9.3):

| Frage | Entscheidung | Folge |
|---|---|---|
| LP-7 | b) Überlänge auch für Aluverbund | keine Tarifänderung, die Überdeckung bei Alu ist gewollt |
| LP-8 | b) Grundanteil bleibt | die Vorschlags-API meldet Gruppen unter dem Ziel nur |
| LP-9 | b) interne Produktion nur Pauschale und Staffel wie heute | kein unsichtbarer Anteil, keine Überlänge für Rollen |
| LP-10 | a) Reihenfolge wie vorgeschlagen | Vectura ändert Überlänge (25 €) und Staffel (−15 %) erst nach Sortiment-Import und Mensura-Schritt 3 |
| F3 | a) Beleg nur lokal | `fragenkatalog/Vectura-Beleg-Comdatek-2026-12-03.md`, nicht im Repository |

**Abholadresse und Versandmail (geprüft 04.12.2026):**
- **Abholadresse:** Sie war im Admin **nicht gespeichert**, das Feld war leer. Vermutlich war noch die alte Admin-Version im Browser geladen, oder das Speichern fehlte. Ich habe „Lohndruckerei XXL GmbH, Nimrodstr. 9 / Gebäude 5, 90441 Nürnberg“ an der Quelle „Interne Produktion“ eingetragen; sie steht jetzt in der Datenbank. Falls du sie selbst eingeben wolltest: Bitte die Administration einmal neu laden (Strg+F5).
- **Versandmail:** Ich habe den Flow kurz aktiviert und eine Testsendung an Bestellung 10311 angelegt. Die Mail kam im MailCatcher an, mit Sendungsnummer, DPD-Link und Absender „Versand Logistik“. **Fehler:** Sie kam auf Englisch, obwohl die Bestellung Deutsch ist. **Behoben in v0.6.1** und im Shop geprüft (Mail auf Deutsch). Flow und Testsendungen habe ich danach wieder zurückgenommen.
- **Die Abholadresse steht nicht in der Versandmail**, und das ist so gewollt. Die Versandmail geht nur bei einem versendeten Paket mit Sendungsnummer raus; bei Abholung gibt es keins. Die Adresse liegt bisher nur in den Warenkorbdaten. Kein Template und keine Mail zeigt sie dem Kunden. Siehe A-1.

**Runde 7:**
- **A-1 c:** Die Abholadresse kommt jetzt in den Checkout und in die Bestellbestätigung. Kern legt die Daten an der Bestellung ab (`kern/abholung-bestellung`), danach baut frontend die Anzeige. Die Mail „Abholbereit“ folgt später, sobald Opus die Fertigstellung meldet.
- **F4 (Runde 8, 04.12.2026): a) eingeschaltet.** Der Flow „Vectura: Versandmail“ ist im Testshop aktiv (Admin-API). Geprüft im MailCatcher mit Testsendung zu Bestellung 10339: Betreff „Ihre Sendung zur Bestellung 10339 ist unterwegs“, Absender „Versand Logistik“, deutsch, DHL-Link. Regel des Benutzers: eine Mail **je Sendung**, nur für echte Versandbestätigungen von Opus (intern) und Lieferanten (über Ordo, 7a). Möglich sind eine Sendung je Position, mehrere Positionen in einer Sendung oder die ganze Bestellung. Abstimmung (04.12.2026):
  - **LieferLotse:** Eine Meldung vom Typ `shipment` ist genau eine Sendung. Für 0.20.2 schlägt LieferLotse vor, die CSV nach Sendungsnummer zu trennen und eine Nummer je Position zuzulassen. Die Freigabe fragt LieferLotse beim Benutzer an.
  - **Opus:** Ein Paketschein entsteht je Sendungsgruppe und kann mehrere Nummern haben, ergibt also eine Mail. „Versendet“ ist erst die Übergabe an den Paketdienst, nicht der Paketschein. Darum soll `shipment.shipped` künftig bei „Versand fertig“ von Opus kommen. Das wird mit `contract/paketschein` umgesetzt; heute ist von Opus noch nichts gebaut.
  - **Ordo (main 9ce5aac):** Ruft nur bei Meldungstyp `shipment` auf, einmal je Meldung mit allen Positionen und Nummern (`ordo:<replyId>`). Nummern je Position: Das Feld heißt `items[].trackingCodes[]` (LieferLotse KONZEPT-EINGANG 70ce0bc). LieferLotse 0.20.2 ist gebaut (main 889b8c4, 04.12.2026). Offen ist, dass Ordo je Nummer eine Sendung anlegt (`ordo:<replyId>:<n>`). Lücke: Schickt ein Lieferant dieselbe Versandbestätigung zweimal, entstehen zwei Sendungen und zwei Mails (Frage 6).
  - **Sammelversand:** Positionen gehen gemeinsam ohne Verpackung raus. Diesen Wunsch des Benutzers klärt Opus mit Ordo.
- **Runde 9 (04.12.2026), entschieden:** 3 c: Sendungen von Hand lösen die Mail nur mit Häkchen „Kunden benachrichtigen“ aus. 4 a: Die Mail nennt die Positionen der Sendung mit Name und Menge. 5 b: Der Flow wird ausgeschaltet ausgeliefert und im Live-Shop von Hand eingeschaltet. 6 a: Vectura erkennt Wiederholungen (gleiche Bestellung, alle Nummern schon in einer nicht stornierten Sendung): keine neue Sendung, keine Mail. Ordo bekommt die Antwort auf seinen Punkt 10 von mir. Auftrag an Kern: Vertrag zuerst auf `contract/versandmail-sendung`.
- **Sammelversand (Benutzer bei Opus, N6):** Bei gleicher Produktionszeit und Adresse gibt die interne Produktion erst frei, wenn alles fertig ist. Externe Lieferanten dürfen zeitversetzt getrennt schicken. Bei gemischten Bestellungen gehen die internen Positionen als eine oder mehrere eigene Sendungen raus, die externen je Position. Mit Opus abgestimmt (04.12.2026): Vectura schlägt die Gruppen vor (Verpackung, Format), Opus übernimmt sie, an der Station „Versand“ lassen sie sich ändern. Die Freigabe-Logik bleibt bei Opus. Festgelegt wird es mit `contract/paketschein`, nach Opus N5, N3, N11 und N9.
- **sort-g18 (zur Info):** geklärt (a). Mensura-Entwicklung meldet am 04.12.2026, dass der Benutzer a) zweimal bestätigt hat, auch in Kenntnis der b)-Meldung. Die Mensura-Demo …0a01 bleibt als Produkt. Für Vectura ändert sich nichts, die Tests nutzen keine Mensura-Sollwerte.
- **Sortiment-Import Mensura (04.12.2026, Mensura main bd352ea):** Abholung ist nur bei alu-3mm, acryl-5mm und folie-a erlaubt. Als Versandklassen gibt es nur plate und roll, `flat` fehlt noch. Der Import übernimmt Versandklasse und Abholung noch nicht, der Mensura-Kern ergänzt das. Die Lieferzeit bei acryl und aluverbund heißt jetzt at-5 … at-0 statt standard und express. Vectura wertet die Lieferzeit noch nicht aus, deshalb geht nichts kaputt. Der Expressanteil kommt mit den Vorschlägen (LP-10 Schritt 2). Shop 200.
- **Tarife mit echten Daten geprüft (04.12.2026, Mensura main c24713c):** Die Versandklassen kommen richtig an: plate (Aluverbund, Acryl), roll (Banner), parcel (Bierdeckel, Rollup) und flat (Etiketten auf Bogen, doppelseitige Aufkleber). Nur plate bekommt den Verpackungszuschlag nach längster Seite: 7 € bei 600 mm, 27 € bei 1.500 mm. Ab 1.200 mm kommen 15 € Überlänge dazu, auch bei Aluverbund (LP-7 b). Alle anderen Klassen zahlen nur die Grundpauschale von 11,90 €. Die 25 € Überlänge und die Staffel −15 % kommen erst nach den Mensura-Vorschlägen (LP-10). **Fehler:** Die Bezeichnung des Verpackungszuschlags kommt in der Store-API auf Englisch („Packaging with edge protection …“).
- **LP-10 Schritt 2 (04.12.2026):** Mensura ist bereit: Die Vorschlagskarte liest `GET /api/_action/ld-vectura/logistics/suggestions` mit den Sortiment-Schlüsseln ohne Präfix. **Bei Vectura gibt es die Route noch nicht.** Es fehlen auch die Kostentabelle `ld_vectura_shipping_cost` und der Import der Comdatek-Startdaten (LOGISTIKPAUSCHALE §6, Schritte 1, 2 und 4). Die Comdatek-Daten bleiben nur lokal (F3 a): Import in den Testshop ja, ins Repo nein. Die Tarifänderung (25 € Überlänge, Staffel −15 %) wartet, bis die Vorschläge übernommen sind. Der Kern-Auftrag liegt beim Benutzer.
- **Antwortformat der Vorschlags-API:** Mensura-Repo `docs/INTEGRATION.md` §7.2 und `src/Resources/app/administration/src/module/ld-mensura/service/vectura-suggestions.example.json`. Mensura erwartet: `revenue` enthält nur den Logistikanteil; `stable:false` heißt „nur Info“; 404 blendet die Karte aus. **Entschieden am 04.12.2026:** Als Express zählen at-0 … at-2, dazu `express` (3 AT, Comdatek-Eilproduktion, an cd-* und folie) und at-05 (ergänzt am selben Tag). Kern hat den Auftrag (Textfehler auf kern/zuschlag-sprache, Vertrag auf contract/logistik-vorschlaege, dann Kostentabelle, Zerlegung und Route).

**Entschieden Runde 12 (04.12.2026, vectura-7):** Der Verpackungszuschlag bleibt eine eigene, nicht löschbare Position. Er zählt nicht als „Position“ und zeigt ein Paket-Symbol. So umgesetzt auf frontend/testbericht-f5-f7 (d757e57).

## Freigaben / Handgriffe des Benutzers

| # | Freigabe | Empfehlung |
|---|---|---|

## Fragen an den Benutzer

| # | Frage | Optionen | Empfehlung | Blockiert |
|---|---|---|---|---|
| 1 | Aufschlag je weiterer Lieferadresse | später (dein Stand: „später entscheiden“) | – | mehrere Lieferadressen je Bestellung |
| 2 | Unterlagen und API-Zugänge (GLS ShipIT, UPS, DPD, Vertragspreise, Comdatek-XML, Versandmails, IMAP) | zurückgestellt bis zur Lieferung | – | Paketscheine (4N Teil 2), EK-Regeln, Sendungen aus XML |

## Fragen an dich (Runde 18)

**18-1 Vectura-Teil für den Sammelversand (Opus N6a) jetzt bauen?**
Opus meldet „Versand fertig“ künftig an Vectura (Vertrag Opus 0.12 auf `contract/paketschein` a17dc8a, mit Vectura
abgestimmt). Vectura braucht dafür eine kleine Erweiterung: Sendungen mit Herkunft „intern“ und dem Gruppennamen von
Opus (`contract/sendung-intern`). Bei Abholung schickt Opus stattdessen „Abholbereit“, darauf kann Vectura die Mail
„Abholbereit“ verschicken (KONZEPT 14, noch nicht gebaut).
- a) Kern baut jetzt beides: zuerst den Vertrag `contract/sendung-intern`, dann die Erweiterung und die Mail „Abholbereit“.
- b) Kern baut jetzt nur die Erweiterung, die Mail „Abholbereit“ kommt später.
- c) Warten, bis Opus 0.12 gemergt ist.
**Empfehlung: a**, weil Opus den Vectura-Teil vor seinem eigenen Kern braucht und die Mail dieselbe Stelle betrifft.
**Blockiert:** Opus N6a („Versand fertig“ mit Kundenmail), Mail „Abholbereit“.
*Stand 05.12.2026:* Opus 0.12 ist gemergt (Opus main 287ad52). Der Vertrag liegt auf `contract/sendung-intern` 08a352d
(jetzt 1879350, von Opus Kern und Ordo gegengelesen und freigegeben). **Entschieden 05.12.2026: a („Ja, beides“).** Vertrag auf main edc171a; gebaut und als v0.12.0 gemergt (main e46d7d8).

**18-2 Häkchen „Kunden benachrichtigen“ und Sendungen an der Bestellung (Administration) jetzt beauftragen?**
Die Schnittstelle gibt es seit Runde 9. In der Administration fehlen noch die Liste der Sendungen an der Bestellung,
das Anlegen und Stornieren von Hand und das Häkchen.
- a) Arbeitsplatz baut es jetzt, parallel zu 18-1 (höchstens zwei Sitzungen gleichzeitig).
- b) Nach 18-1, dann zeigt die Liste gleich auch Sendungen mit Herkunft „intern“ (Opus) richtig an.
- c) Später.
**Empfehlung: b**, weil die Liste dann in einem Zug alle Herkünfte kennt und die VM nicht doppelt baut.
**Blockiert:** Sendungen von Hand mit Kundenmail in der Administration (bis dahin nur über die API).
**Entschieden 05.12.2026: b** (nach 18-1). Auftrag an Arbeitsplatz, sobald kern/sendung-intern gemergt ist.

## Direkt bei dir (Runde 18)

- **Comdatek-Startdaten für die Logistik-Vorschläge:** Die Tabelle `ld_vectura_shipping_cost` im Testshop ist leer.
  Der Import (`ld-vectura:shipping-cost:import`) ist fertig, er braucht aber die CSV aus
  `docs/werkzeuge/comdatek-auswertung.js`, gelesen in deinem angemeldeten Comdatek-Konto. Das Anmelden übernimmst du,
  danach liest eine Sitzung nur. Die CSV kommt nach `docker/backups/` und bleibt nur lokal (F3 a). Danach
  importiert Vectura-Entwicklung im Testshop, und Mensuras Vorschlagskarte zeigt echte Zahlen.
  *05.12.2026:* **erledigt:** 500 Aufträge (15.04.–04.12.2026) gelesen, CSV und Mapping lokal in `docker/backups/comdatek-*-2026-12-05.local.*`, 691 Kosteneinträge (4.373,90 €) im Testshop importiert, Vorschlags-API liefert 58 Vorschläge.

## Stand (Runde 19)

- Fertig und gepusht: `main` edc171a (Vertrag Sendungen intern für Opus N6a, v0.11.2 Positionszähler nur Ware,
  v0.11.1 Verpackungszuschlag in der E-Rechnung). Hauptordner frei, sauber.
- Comdatek-Startdaten im Testshop: 691 Kosteneinträge (4.373,90 €), Vorschlags-API liefert 58 Vorschläge.
- *Nachtrag:* Kern-Karte erledigt, im Shop getestet und als v0.12.0 gemergt (main e46d7d8, gepusht). 18-2 geht jetzt an Arbeitsplatz. Pecunias Befund (E-Rechnung bei gemischten Steuersätzen) ist entschieden: kommt mit in die Kern-Karte.

## Fragen an dich (Runde 19)

**19-1 Drei Comdatek-Folien ohne passendes Mensura-Material: anlegen lassen?**
GF E201 (rund 200 Positionen), GF E218 und Orajet 3640 kommen bei Comdatek vor, haben in Mensura aber kein eigenes
Material. Ihre Versandkosten zählen deshalb nur auf die Kalkulation „folie-weiss“, nicht auf ein Material.
- a) Mensura legt die drei Materialien an, danach importiert Vectura-Entwicklung die Kosten neu (dauert Minuten).
- b) So lassen; die Vorschläge je Kalkulation reichen.
- c) Später, wenn die Folien im Shop verkauft werden.
**Empfehlung: c**, solange die Folien nicht im Shop angeboten werden, bringt ein Material dort keinen Vorschlag.
**Blockiert:** nur Vorschläge je Material für diese drei Folien.

## Direkt bei dir (Runde 19)

- **Kern-Karte starten:** „Vectura Kern: Sendungen intern, Abholbereit, E-Rechnung“ (Entscheidung 18-1 a; dazu,
  entschieden 05.12.2026 „Ja, mit beheben“: E-Rechnung bei gemischten Steuersätzen nach Pecunias Vorlage). Danach testet
  Vectura-Entwicklung im Shop und fragt dich nach dem Merge.

*Entschieden 06.12.2026 (direkt gefragt, aus dem Opus-Test N6a):*
- Angehängte Positionen bei gleicher Sendungsnummer: **Ereignis ohne Mail** (`shipped` mit `supplement: true`, Vertrag 5.3, Ordo liest gegen).
- Lieferstatus „teilweise versandt/versandt“ automatisch: **jetzt bauen** (KONZEPT §6).
- Beides mit dem Mailtext-Fehler (Link-Satz ohne Link) auf `kern/sendung-status`. Daneben warten auf den Merge: `contract/sendung-actor` bd763a4, `kern/sendung-actor` b267482 und `arbeitsplatz/sendungen-bestellung` (im Shop getestet, Fund: Zuschlagsposition im Dialog, wird behoben).

## Stand (Runde 20)

- `main` e46d7d8 (v0.12.0: Sendungen intern für Opus, Mail „Abholbereit“, E-Rechnung je Steuersatz), gepusht; Hauptordner frei.
  Mit Opus Ende zu Ende getestet: „Versand fertig“ (mit/ohne Nummer und Benachrichtigung, Wiederholung, Ablehnung) und „Abholbereit“.
- Laufen, noch nicht gemergt:
  - `contract/sendung-actor` und `kern/sendung-actor`: Sendungsliste nennt, wer gemeldet bzw. storniert hat.
  - `arbeitsplatz/sendungen-bestellung` (18-2): im Shop getestet, Fund wird behoben (Zuschlag im Dialog).
  - `kern/sendung-status` (in Arbeit): Ereignis für angehängte Positionen, Lieferstatus, Mailtext ohne Link, Abholhinweis.
- Danach: gemeinsamer Shop-Test, dann Merge nach deinem OK.

## Fragen an dich (Runde 20)

**20-1 (aus 19-1) Drei Comdatek-Folien ohne passendes Mensura-Material: anlegen lassen?**
GF E201 (rund 200 Positionen), GF E218 und Orajet 3640 haben in Mensura kein eigenes Material; ihre Versandkosten zählen
nur auf die Kalkulation „folie-weiss“.
- a) Mensura legt die drei Materialien an, Vectura-Entwicklung importiert die Kosten neu (Minuten).
- b) So lassen, die Vorschläge je Kalkulation reichen.
- c) Später, wenn die Folien im Shop verkauft werden.
**Empfehlung: c.** **Blockiert:** nur Vorschläge je Material für diese drei Folien.
**Entschieden 06.12.2026: c** (später, wenn die Folien im Shop verkauft werden; kein Auftrag an Mensura).

## Direkt bei dir (Runde 20)

- keine (Kern und Arbeitsplatz laufen; die Merge-Freigabe frage ich dich direkt, sobald der Shop-Test steht)

*Nachtrag 06.12.2026:* Runde-20-Stand ist gemergt als **v0.13.0** (main 395683f, gepusht): Vertrag und Kern „wer hat gemeldet“, Nachtrag-Ereignis (supplement), Lieferstatus, Mailtexte, keine Nullmengen, Sendungen an der Bestellung (18-2). Live-Handgriff: Shopware-Flows „Shipment enters status shipped / partially shipped“ ausschalten (ENTWICKLUNG.md).

## Stand (Runde 21)

- `main` 395683f (v0.13.0), gepusht, Hauptordner frei. Enthält: Sendungen an der Bestellung, Lieferstatus aus Sendungen,
  Nachtrag-Ereignis für Ordo, Abholbereit-Mail mit Bestellnummer. Mit Opus (Oberfläche und Opus-Kern-Test) und Ordo abgestimmt.
- Nichts in Arbeit, keine Sitzung offen. Als Nächstes: Durchsicht von Opus' Vertragsentwurf N6c (`contract/n6c`), sobald er kommt.
- Offen, aber nicht beauftragt: N6b (Paketlabel über Vectura, wartet auf Carrier-Zugänge), Tarifänderung nach den Mensura-Vorschlägen (LP-10).

## Fragen an dich (Runde 21)

keine eigenen. Anmerkungen zu den Opus-Fragen:
- **Zu R21-1 (`params` bei Hinweisen):** Vecturas Warnungen tragen die Einzelheiten heute schon als Felder, z. B.
  `trackingCode` bei `carrier_unknown`/`tracking_code_invalid`, `orderLineItemId`, `ordered`, `reported` bei
  `quantity_exceeded`, `shipmentId`, `trackingCodes`, `addedLineItems` bei `duplicate_tracking` (sendungen.md §1).
  Opus kann sie ohne Vertragsänderung lesen. Ein zusätzliches `params` wäre eine Verdopplung; Aufwand bei Vectura gering,
  aber unnötig. Vectura empfiehlt deshalb a) mit dem Zusatz „Opus liest die vorhandenen Felder“.
- **Zu R21-2 (Abholung erkennen):** Einwand gegen „Versandart entscheidet“: Das Feld `ld_vectura_pickup` trägt auch
  Abholadresse, Hinweis und Abholdatum, die braucht die Abholbereit-Mail weiter. Vorschlag stattdessen: Vectura hält das Feld
  aktuell, d. h. wird die Versandart der Lieferung im Admin von Abholung weg geändert, löscht Vectura das Feld (und legt es
  beim Wechsel auf Abholung an). Dann bleibt der Vertrag gleich und Opus muss nichts ändern. Aufwand: klein (Subscriber auf
  `order_delivery.written`, Tests), Bau im Kern nach N6c.

## Direkt bei dir (Runde 21)

keine

*Nachtrag 06.12.2026 (N6c gegengelesen):* Versand mit Teilmengen passt zu Vectura 0.13 ohne Änderung. Für die Mail
„Abholbereit“ mit Teilmenge nimmt Opus `shipmentGroup.lineItems[{orderLineItemId, quantity}]` in Vertrag 0.13 auf;
sobald das auf Opus-main ist, stellt der Vectura-Kern die Mail auf diese Mengen um (kleiner Auftrag, wird dann vergeben).

*Entschieden 06.12.2026 (Runde 21, Opus-Fragen):*
- opus-r21-1: **b** – Opus liest Vecturas vorhandene Warnungsfelder, kein `params`, keine Vertragsänderung.
- opus-r21-2: **c** – Vectura hält `ld_vectura_pickup` aktuell, **in beide Richtungen** (Versand ↔ Abholung im Admin) und
  überall, wo es zählt. Benutzer: „Sofern von "Versand" auf "Abholung" manuell gewechselt wird, oder umgekehrt, soll dies
  entsprechend auch überall angepasst werden.“

**Geplanter Kern-Auftrag nach Opus N6c (auf Opus-main):**
1. Mail „Abholbereit“: Mengen aus `shipmentGroup.lineItems` (Teilmengen).
2. Wechsel der Versandart im Admin (Subscriber auf `order_delivery.written`):
   - auf Abholung: `ld_vectura_pickup` neu anlegen (Adresse, Hinweis, Abholdatum wie im Checkout);
   - weg von Abholung: Feld entfernen;
   - mitziehen: Abholbereit-Mail (nur mit Feld), Versandmail und Sendungen (bei Abholung keine Sendung nötig), Lieferstatus,
     Anzeige in Konto/Bestellung (Storefront liest das Feld schon);
   - Versandkosten: Shopware rechnet beim Ändern der Versandart im Admin neu; prüfen, dass Vecturas Betrag (Abholung 0 €,
     Versand nach Tarif) dabei richtig entsteht, sonst Hinweis in der Administration.
   - Opus prüft seine Seite (liest weiter das Feld), Abstimmung mit Opus vor dem Bau.
   - Mit Opus abgestimmt (06.12.): neues Ereignis `ld_vectura.pickup.changed` (PHP + Flow, nur bei echtem Wechsel),
     Vertragsentwurf auf `contract/pickup-wechsel` 6389a56 (gepusht), von Opus gegengelesen, auf main gemergt (06.12.); Bau läuft auf `kern/abholung-wechsel`. Wechsel nach „Abholbereit“ oder „Versand fertig“:
     nichts zurücksetzen oder stornieren, nur Hinweis an der Bestellung in der Administration (Teil für Arbeitsplatz).

## Stand (Runde 22)

- `main` 5b3597b (v0.13.0 und Vertrag „Wechsel Versand ↔ Abholung“), gepusht, Hauptordner frei.
- Läuft: Vectura Kern auf `kern/abholung-wechsel` (Abholbereit-Mail mit Teilmengen aus Opus 0.13, Abholfeld beim Wechsel
  der Versandart nachführen, Ereignis `ld_vectura.pickup.changed`). Danach Shop-Test, gemeinsamer Teilmengen-Test mit Opus,
  Merge nach deinem OK.

## Fragen an dich (Runde 22)

**22-1 Weiteres Paket ohne Stückzahl: was steht in Kundenmail und Sendung?** (hängt mit Ordo F25 zusammen)
Lieferanten melden meist nur Paketnummern. Vectura nimmt ohne Stückzahl die offene Menge; ist die Position schon ganz
versendet (zweites Paket derselben Position), trägt Vectura seit 0.13 wieder die **bestellte** Menge ein, mit Warnung
`quantity_exceeded`. Folge: Die Kundenmail zum zweiten Paket sagt z. B. „500 × Aluverbund“, obwohl im Paket nur ein Teil ist.
- a) So lassen (bestellte Menge + Warnung).
- b) Ohne Stückzahl zeigt die Mail beim weiteren Paket die Position ohne Menge („weiteres Paket zu: Aluverbund“), die Sendung
  merkt sich „Menge unbekannt“; Lieferstatus und Ordo-Zählung bleiben unverändert (passt zu F25 a).
- c) Weitere Pakete ohne Stückzahl an die erste Sendung anhängen (nur Sendungsnummer dazu, keine zweite Mail).
**Empfehlung: b** – der Kunde bekommt die Paketnummer mit Link, aber keine falsche Stückzahl; kleiner Umbau im Kern.
**Entschieden 06.12.2026: b** (Mail „weiteres Paket zu: …“ ohne Menge, Sendung merkt „Menge unbekannt“; Lieferstatus und Ordo-Zählung bleiben; Ordo F25 a, Anzeige „Komplett versendet“). Bau im Kern auf `kern/abholung-wechsel`.
**Blockiert:** nichts. **Zu Ordo F25:** Vectura passt zu a) (ohne Stückzahl = offene Menge = komplett, Lieferstatus „versandt“);
bei b) oder c) von F25 ändert sich an Vectura nichts.

## Direkt bei dir (Runde 22)

keine

*Nachtrag 06.12.2026:* `kern/abholung-wechsel` 2e2d9af im Shop getestet (Wechsel per API und über Entwurfsversion, Feld,
Ereignis, Vermerk). Befunde: Shopware 6.7 sperrt die Versandart in der Bestellbearbeitung und rechnet Versandkosten nicht
neu; „Neu berechnen“ entfernt den Verpackungszuschlag (Fehler, Kern behebt). **Entschieden: eigener Knopf „Versandart
umstellen“** an der Bestellung (Kern-Endpunkt mit Neuberechnung nach Tarif, Arbeitsplatz-Karte „Vectura Arbeitsplatz:
Versandart umstellen“ wartet auf Start).

*Entschieden 06.12.2026 (direkt):* Versandart umstellen – weichen die gespeicherten Versandkosten vom Tarif ab (von Hand
gesetzt oder Tarif inzwischen geändert), bleiben sie stehen, mit Warnung `manual_shipping_costs` im Dialog („Ja, so lassen“).

## Stand (Runde 23)

- `main` 5b3597b (v0.13.0), gepusht, Hauptordner frei und sauber.
- `kern/abholung-wechsel` (bis 23d7e9f) **im Shop bestanden** (06.12.2026), 234 Tests grün:
  - Abholbereit-Mail nur mit der gemeldeten Teilmenge (Opus `shipmentGroup.lineItems`);
  - Knopf-Endpunkt „Versandart umstellen“ mit Neuberechnung nach Tarif (DHL ↔ Abholung, Beträge stimmen), Warnungen als
    Objekte (`had_shipments`, `pickup_ready_sent`, `manual_shipping_costs`, `shipping_method_blocked` mit Grund, `cart_errors`);
  - „Neu berechnen“ behält den Verpackungszuschlag;
  - weiteres Paket ohne Stückzahl (22-1 b): Mail „weiteres Paket zu: …“, Sendung mit `quantity: null` + `quantityUnknown`.
- Nächster Schritt: Arbeitsplatz baut Knopf und Dialog, danach gemeinsamer Shop-Test und Merge als **0.14.0** nach deinem OK;
  anschließend gemeinsamer Teilmengen-Test (30/20) mit Opus.

## Fragen an dich (Runde 23)

keine

## Direkt bei dir (Runde 23)

- Karte **„Vectura Arbeitsplatz: Versandart umstellen“** starten (Knopf, Dialog vorher → nachher, Vermerk, „Menge unbekannt“
  in der Sendungskarte). Sie blockiert 0.14.0.

## Fragen an dich (Runde 24)

**24-1 Positionen in Vectura mit „Bestellnummer - Position“ nennen?** (hängt an Ordo F27)
Vectura nennt Positionen heute nur mit Menge und Name: Versandmail, Abholbereit-Mail („2 × Aluverbund“) und
Sendungskarte in der Administration. Eine Positionsnummer steht nirgends. Nach deiner Anmerkung aus Runde 23 steht im
Betrieb überall „269453 - 1“ (Bestellnummer, Leerzeichen, Bindestrich, Leerzeichen, Position).
- a) So lassen (nur Menge × Name).
- b) Überall die Schreibweise aus F27 voranstellen: „269453 - 1: 2 × Aluverbund“ in Mails und Sendungskarte, aus
  Bestellnummer und Positionsnummer der Bestellung, gleiche Schreibweise wie Ordo/Opus.
- c) Nur intern (Sendungskarte, Lieferantenmeldungen), Kundenmails bleiben ohne Nummer.
**Empfehlung: b**, sobald F27 die Schreibweise festlegt. Der Kunde kann so jede Rückfrage genau zuordnen. Der Umbau im Kern ist klein.
**Blockiert:** nichts. Die Nummer der Bestellung selbst (Nummernkreis, z. B. „26…“) kommt aus Shopware, nicht aus Vectura.
**Entschieden 06.12.2026: b** (Ordo F27 a: „Best.-Nr. - Pos.“ überall). Kern-Auftrag nach 0.14.0: Positionsangabe „269453 - 1: 2 × …“ in Versandmail, Abholbereit-Mail und Sendungskarte.

## Fragen an dich (Runde 25)

**vec-25-1 Reklamation „Transportschaden“: Vectura-Teil bauen?** (setzt Ordo F29 a voraus)
Hintergrund: Ordo führt Reklamationen (fragenkatalog/VORSCHLAG-REKLAMATION.md, Abschnitt „Vectura“). Vectura liefert die
Sendung zur Position, hilft bei der Schadensmeldung beim Versanddienstleister und verschickt den Ersatz.
- a) Bauen wie im Vorschlag: Schadensfrist und Link je Versanddienstleister, Hinweis „Schaden melden bis …“ mit Datenblock
  an der Sendung, „gemeldet am“ und Aktenzeichen, Ersatzsendung ohne neue Versandkosten mit eigener Mail.
- b) Nur den Ersatzversand (ohne Schadensmeldung).
- c) Später.
**Empfehlung: a**, ohne Schnittstelle zum Versanddienstleister. Die Schnittstelle kommt mit N6b, sobald es Zugänge gibt.
**Blockiert:** nichts; setzt F29 a voraus.
**Entschieden 06.12.2026: a** (Ordo F29 a). Anmerkungen des Benutzers: Transportschäden unverzüglich melden; Druck- bzw.
Konfigurationsfehler 2 Werktage nach Erhalt, danach über den Kundenservice (Antrag bleibt möglich). Reklamationen gehen
zuerst an den Lieferanten bzw. Produzenten (Mail mit Bildern und Grund); erst nach dessen Entscheidung wird reguliert
(Ordo Vertrag 1.10). Für Vectura heißt das: Ersatzversand erst nach der Entscheidung, ausgelöst von Ordo/Opus wie jede
Sendung; die Schadensfrist beim Versanddienstleister läuft unabhängig davon ab Zustellung.

*Vorgemerkt (nicht bauen):* Auswertungen (fragenkatalog/VORMERKUNG-AUSWERTUNGEN.md). Vectura speichert Versandkosten,
Versanddienstleister, Zeitpunkte (versendet, Schaden gemeldet; zugestellt erst mit Sendungsverfolgung) und den Bezug
„Best.-Nr. - Pos.“ als Felder mit stabilen Schlüsseln.

*Nachtrag 06.12.2026:* **v0.14.0 auf main** (0511c1a, Merge 2f724e4): Versandart umstellen mit Trockenlauf (Knopf und Dialog), Abholbereit mit Teilmengen, weiteres Paket ohne Stückzahl. Im Shop getestet (API und Browser).

*Nachtrag 06.12.2026:* **v0.15.0 auf main** (6d8146b, Merge 2be8618): Positionsnummer „Best.-Nr. - Pos.“ in Versandmail, Abholbereit-Mail, Sendungskarte und Dialog. Reklamation Transportschaden: Kern fertig auf `kern/reklamation` (ec5c64b, Ordo und Opus gegengelesen), Administration folgt.

## Fragen an dich (Runde 26)

**vec-26-1 Absender als feste Schnittstelle für andere Plugins?** (aus der Code-Prüfung in der Nacht vom 06./07.12.2026)
Das Partnerportal zeigt den Absender einer Sendung an. Es liest dafür die Vectura-Einstellungen `LdVectura.config.sender*`
selbst aus und setzt den Absender nach eigener Logik zusammen. Vectura macht das intern im `SenderResolver` (Absender je
Verkaufskanal, Schnappschuss an der Bestellung). Der `SenderResolver` ist aber kein Teil des Vertrags. Ändert Vectura die
Einstellungen oder die Regel, zeigt das Portal einen falschen Absender.
- a) Vectura bietet einen öffentlichen Dienst `SenderProvider::forOrder(orderId)` bzw. `forSalesChannel(id)` an. Der Dienst
  liefert den Absender der Bestellung (Schnappschuss, sonst die aktuelle Regel). Vectura nimmt ihn in den Vertrag auf, und
  das Partnerportal stellt auf ihn um. Für den Sendungsstatus gibt es so einen Dienst schon:
  `ShipmentStatusProvider::forOrder()`, Vertrag sendungen.md.
- b) So lassen. Das Portal liest weiter die Einstellungen.
**Empfehlung: a.** Der Umbau ist klein (Kern: ein Dienst und ein Vertragsabschnitt), und es bleibt eine Regel an einer Stelle.
**Blockiert:** nichts.
**Entschieden 07.12.2026: a.** Vectura bietet `SenderProvider::forOrder` / `forSalesChannel` an (Schnappschuss, sonst aktuelle Regel), im Vertrag. Das Partnerportal stellt auf diesen Dienst und auf `ShipmentStatusProvider::forOrder()` um und löscht beim Leeren des Warenkorbs nur entfernbare Positionen. Abstimmung zum Vertrag direkt mit Partnerportal.

*Nur zur Info (Partnerportal):*
- Beim Leeren des Warenkorbs schickt das Portal die Vectura-Zuschlagsposition `lv-surcharge-format` mit zum Löschen.
  Diese Position ist nicht entfernbar, deshalb antwortet die API mit 400 („not removable“). Das Portal sollte nur entfernbare
  Positionen löschen.
- Der ShipmentProvider des Portals rechnet den Sendungsstatus selbst aus, statt `ShipmentStatusProvider::forOrder()` zu
  nutzen. Das ist dieselbe Logik zweimal.

*Nachtrag 07.12.2026 (Nacht):* **Reklamation „Transportschaden“ fertig zum Merge als v0.16.0** (kern/reklamation 956eac8, arbeitsplatz/reklamation b087559). Getestet wurde eine Testzusammenführung mit main: 254 Tests grün, Admin an Bestellung 10366 geprüft (Fälle je Reklamation zusammengefasst, unbekannter Versanddienstleister, Ersatzsendung „Ersatz · REKLA_10366 - 1“), Mailtext mit Zeilenumbruch. Wartet auf dein „Ja, mergen“.
Code-Prüfung der Nacht: keine Fehler in Vectura, kein toter Code, Snippets de/en vollständig (447/447), alle API-Routen mit Rechten, Warenkorb ohne N+1 (Neuberechnung aller Plugins zusammen ~70 ms). Deshalb gibt es keinen Aufräum-Commit.
*Nachtrag 07.12.2026 (Nacht, Tempo Admin):* `arbeitsplatz/snippets-api` (21bd54e) importiert die Admin-Snippets nicht mehr fest ins Bundle. Shopware liefert sie ohnehin über `/api/_admin/snippets` (Tipp von Opus). Das Vectura-Admin-Bundle schrumpft von 216 auf 154 KB (gzip von 54 auf 36 KB). Im Admin getestet (Sendungskarte, Übersicht): Texte vollständig. Wird mit v0.16.0 gemergt, wenn du zustimmst.
Kleiner Fund: Die Übersicht „Ausbaustand“ führt die Mail „Abholbereit“ noch als geplant, obwohl sie fertig ist. Ich korrigiere das beim nächsten Arbeitsplatz-Schritt.
*Nachtrag 07.12.2026:* **v0.16.0 auf main** (Merges bec188b, caa8acf, 74b816a; Version 8ecff68; Build d05f768). Enthält die Reklamation „Transportschaden“ (Schadensfrist, Schadensmeldung, Ersatzsendung) und die Admin-Snippets über die API. Vorher kam Admin-Design 1.5.0 (9b8a4fb, Build a2e297d). 254 Tests grün, im Shop geprüft.
*Nachtrag 07.12.2026:* **v0.16.1 auf main** (Merge f93ab19, Version 07ee4e9, Build siehe git log): Chip „Ersatz“ neutral (Admin-Design 1.6.0, b19afe3), Storno-Grund „Sonstiges“ bzw. „Anderer Grund (…)“, Mail „Abholbereit“ im Ausbaustand unter „Vorhanden“. 254 Tests grün.
*Nachtrag 07.12.2026 (vec-26-1):* Partnerportal braucht genau die vorhandenen Absenderfelder (mit department), countryIso in Großbuchstaben, null, wenn nichts gesetzt ist. Den Warenkorb leert das Portal nicht: Der 400 auf lv-surcharge-format kam aus einem Testskript des Portals, das jetzt nur noch entfernbare Positionen löscht. Die Umstellung auf ShipmentStatusProvider::forOrder() ist im Portal vorgemerkt.

*Nachtrag 07.12.2026 (vec-26-1 umgesetzt):* SenderProvider ist in v0.17.0 auf main (Merge 3b1d361, Version 7954a80), im Shop getestet (261 Tests grün, Kanal und Schnappschuss richtig, null bei unbekannter Bestellung). Das Partnerportal kann umstellen.

## Stand (Runde 27)
- v0.17.0 auf main (07.12.2026): SenderProvider (vec-26-1 a). Davor v0.16.0 (Reklamation „Transportschaden“, Snippets-API) und v0.16.1 (Befunde).
- Wartet auf andere: Partnerportal stellt nach Stufe 3f auf SenderProvider und ShipmentStatusProvider um; gemeinsamer Teilmengen-Test 30/20 und Test der Ersatzlieferung mit Opus (Opus meldet sich).
- Offen, aber nicht beauftragt: N6b (Paketlabel und Sendungsverfolgung, wartet auf Carrier-Zugänge); Auswertungen (vorgemerkt).

## Fragen an dich (Runde 27)
Keine.

## Direkt bei dir (Runde 27)
- **vec-27-d1** Die Bereichssitzungen „Vectura Kern“ und „Vectura Arbeitsplatz“ sind fertig, ihre Branches sind gemergt. Sie können archiviert werden (die Worktrees bleiben bestehen). Freigabe bitte direkt in der Sitzung „Vectura-Entwicklung“. **Erledigt 07.12.2026:** beide archiviert.

## Fragen an dich (Runde 28)
Keine.

## Direkt bei dir (Runde 28)
Nichts. Admin-Design 1.7.0 ist übernommen, die Design-Klasse an der Löschabfrage wird gerade nachgezogen (vom Benutzer direkt freigegeben). Weiter warten: Umstellung im Partnerportal, gemeinsamer Test mit Opus.

## Fragen an dich (Runde 29)
Keine.

## Direkt bei dir (Runde 29)
Nichts. Seit Runde 28 erledigt: Design-Klasse an der Löschabfrage (main 82b30db), im Browser geprüft. Weiter warten: Umstellung im Partnerportal, gemeinsamer Test mit Opus.

## Fragen an dich (Runde 30)
Keine.

## Direkt bei dir (Runde 30)
Nichts. Seit Runde 29 erledigt: 19 gemergte Branches gelöscht (wart-30-2, vom Benutzer direkt freigegeben). Weiter warten: Umstellung im Partnerportal, gemeinsamer Test mit Opus.

## Fragen an dich (Runde 31)
Keine.

## Direkt bei dir (Runde 31)
- **vec-31-d1 Versionsnummer v0.17.1 vergeben?** Seit v0.17.0 sind zwei kleine Admin-Änderungen auf main: das Admin-Design 1.7.0 und die Design-Klasse an der Löschabfrage. Mit v0.17.1 bekommen sie eine eigene Versionsnummer, sodass man im Shop sieht, welcher Stand installiert ist. Ohne neue Nummer gehen sie mit der nächsten Version mit. Empfehlung: v0.17.1 vergeben (nur Versionsnummer und Notiz, kein neuer Build nötig). Freigabe bitte direkt in der Sitzung „Vectura-Entwicklung“. **Erledigt 07.12.2026:** v0.17.1 vergeben.

*Nachtrag Runde 31 (Antwort des Benutzers):* umg-30-6 a: Zuerst kommt V3 (beim Anlegen einer Sendung setzt Ordo die Position automatisch auf „versendet“), dazu Ü1 und Ü2. V1 und V2 folgen später als eigenes Projekt. Die Koordination liegt bei der Umgebung. Vectura liefert dafür das vorhandene Ereignis `ld_vectura.shipment.*`; braucht Ordo mehr, meldet es sich.

## Stand (Runde 32, 08.12.2026)
- **Deutsche Post und interne Produktion:** Der Versanddienstleister „Deutsche Post“ ist neu. GLS, DPD, DHL, Post und UPS gehören jetzt zur „Internen Produktion“ (main 6c68a63).
- **Freier Name des Versanddienstleisters (`carrierName`), deine Antwort „Ja, carrierName“:**
  - Der Vertrag steht in `sendungen.md` 1.1 (main 0eac232). Ordo prüft ihn gerade.
  - Was es bewirkt: Eine Lieferantenmeldung kann den Dienstleister jetzt als Text mitbringen, z. B. „Spedition Müller“. Vectura speichert diesen Namen und zeigt ihn an der Sendung an.
  - Was es nicht bewirkt: Der Name bringt keine Tarife und keine Sendungsverfolgung mit.
  - Umsetzung: kern/carrier-name dac4833 und arbeitsplatz/carrier-farben 39a386b, dazu die Carrier-Farben aus Admin-Design 1.8.2.
  - Für die neue Plugin-Version brauche ich deine Freigabe.
- *Nachtrag 08.12.2026:*
  - **v0.18.0** ist freigegeben und gepusht (main 2a8fc6d).
  - **Ordo** schickt `carrierName` mit (Ordo main 6409124, Vertrag 1.12).
  - **V3 ist bei Ordo live:** Eine Vectura-Sendung schaltet die Lieferanten-Positionen auf „Komplett versendet“. Getestet an Bestellung 10006, die Testsendung `shoptest-v3:01a1efee` bleibt dort liegen.

## Fragen an dich (Runde 32)
Keine.

## Direkt bei dir (Runde 32)
Keine. Aus Runde 31 ist alles erledigt: v0.17.1 am 07.12. vergeben. Seit Runde 31 erledigt: carrierName (Vertrag und Umsetzung) und v0.18.0, beides am 08.12.

## Fragen an dich (Runde 33)
**vec-33-1 Wann baut Vectura das Modul „Termine“ (Liefertermin und Countdown)?**

*Hintergrund:* Im Shop soll der Kunde zu jeder Produktionszeit sehen, wann die Ware wahrscheinlich ankommt. Dazu kommt ein Countdown: „Bestellung und Druckdaten bis 11:30 Uhr, dann Lieferung am …“. Dass Vectura das baut, hast du schon entschieden (docs/TERMINE.md). Gebaut ist davon noch nichts. Das Partnerportal wartet darauf, für Schritt 3e (Liefertermin im Portal).

*Was die Entscheidung bewirkt:* Sie legt fest, ob ich jetzt anfange und mit welchen Annahmen. Der erste Schritt umfasst:
- den Kalender mit Arbeitstagen und Feiertagen,
- die Produktionszeiten je Lieferant bzw. für die interne Produktion,
- die Terminberechnung,
- eine Schnittstelle (Store-API), über die Shop, Portal und Konfigurator den Termin abfragen.

Der Countdown im Shop und das Verschieben von Terminen durch Ordo folgen danach.

- **a) Jetzt starten, mit meinen Vorschlägen für die offenen Punkte.** Alle sind später in der Administration änderbar:
  - **Annahmeschluss** (Uhrzeit, bis zu der Bestellung *und* vollständige Druckdaten da sein müssen, damit der Tag als erster Produktionstag zählt): 11:30 Uhr, bei 0,5 Arbeitstagen 11:00 Uhr.
  - **Samstag:** weder Produktions- noch Zustelltag.
  - **Positionen mit unterschiedlicher Produktionszeit:** Sie gehen gemeinsam zum spätesten Termin raus, eine Teillieferung gibt es nicht automatisch.
  - **Feiertage:** Es zählen die Feiertage am Ort der Produktion. Die Feiertage am Zielort kommen später.
  - **Produktionszeiten je Lieferant:** Ich lege sie als Beispiel an, du pflegst die echten Werte in der Administration.

  *Folge:* Das Partnerportal kann Schritt 3e bald angehen. Kunden-Zustimmung bei einem verschobenen Termin kommt erst mit Ordo.
- **b) Erst die sechs offenen Fragen aus TERMINE.md einzeln mit dir klären, dann starten.** *Folge:* genauer, aber das Partnerportal wartet eine Runde länger.
- **c) Später.** *Folge:* Das Partnerportal bleibt bei 3e stehen, im Shop gibt es weiter nur Mensuras Hinweis zum Annahmeschluss.

**Empfehlung: a.** Die Vorschläge sind die üblichen Werte im Druck, und jeder lässt sich ohne neue Version umstellen.

## Direkt bei dir (Runde 33)
Keine.

*Antwort des Benutzers (08.12.2026):* vec-33-1 **b**. Erst werden die sechs offenen Fragen aus TERMINE.md §8 geklärt, dann wird gebaut. Meine Notiz „a“ war ein Lesefehler („starteb“ = „starte b“), korrigiert. Die Kern-Sitzung ist angehalten.
*Antworten zu vec-33-1 b (direkt in der Sitzung, 08.12.2026):*
- **Annahmeschluss:** 11:30 Uhr, bei 0,5 Arbeitstagen 11:00 Uhr. Bestellung und Druckdaten müssen beide bis dahin da sein.
- **Produktionszeiten:** Vectura legt Beispielwerte an, die echten Werte pflegst du selbst.
- **Samstag:** weder Produktions- noch Zustelltag.
- **Unterschiedliche Produktionszeiten:** Positionen gehen immer getrennt raus, mit eigener Versandpauschale je Position (Idee; Ausgestaltung in den Tarifen später mit Rückfrage).
- **Verschobener Termin:** Der Kunde wird nur informiert.
- **Feiertage:** Es zählen nur die am Produktionsort.

Die Antworten stehen in TERMINE.md §8 (main).

*Freigabe des Benutzers (08.12.2026):* Vertrag `termine.md` freigegeben, als **v0.19.0** gemergt (Vectura main 68321e9). Partnerportal und Mensura sind informiert. Offen: Mensura-Werte ohne Profil, Laufzeiten Österreich, Admin-Oberfläche (Bereich Arbeitsplatz), Versandpauschale je Position.

## Stand (Runde 34, 08.12.2026)
Erledigt seit Runde 33:
- Deine sechs Termin-Fragen (TERMINE.md §8) sind direkt in der Sitzung geklärt.
- Modul „Termine“ gebaut, getestet, Vertrag `termine.md` von dir freigegeben, als **v0.19.0** auf main (68321e9).
  Der Shop rechnet jetzt Liefertermine vorwärts („bis wann kommt es?“) und rückwärts („bis wann muss ich bestellen?“).
- Produktionszeiten für alle Mensura-Lieferzeiten ergänzt (at-0 wie 0,5 Arbeitstage, deine Entscheidung; at-4/6/8 neu), main 6060d24.
- Vorher in Runde 33: v0.18.0 (freier Name des Versanddienstleisters, Deutsche Post).

## Fragen an dich (Runde 34)
**vec-34-1 Liefertermine nach Österreich**
*Hintergrund:* Der neue Liefertermin rechnet aus Produktionszeit plus Laufzeit des Pakets. Für Deutschland sind
Laufzeiten hinterlegt, für Österreich nicht. Heute zeigt der Shop bei einer Lieferadresse in Österreich deshalb keinen
Termin an („keine Laufzeit“); bestellen kann der Kunde trotzdem.
- **a)** Laufzeit Österreich mit 2 Werktagen hinterlegen (übliche Paketlaufzeit DE → AT). Kunden in Österreich sehen
  ebenfalls einen Termin; ist er zu knapp, kann es Rückfragen geben.
- **b)** Laufzeit 3 Werktage, vorsichtiger. Der Termin ist sicherer, wirkt aber einen Tag später.
- **c)** Vorerst keinen Termin für Österreich anzeigen (wie heute).
*Empfehlung: a*, du kannst den Wert später in der Administration jederzeit ändern. Wenn du nicht nach Österreich
lieferst, **c**.

**vec-34-2 Was baut Vectura als Nächstes?**
*Hintergrund:* Die Terminrechnung läuft, aber Kalender (Feiertage, Arbeitstage) und Produktionszeiten kann man bisher
nur in der Datenbank ändern. Daneben warten weitere Themen.
- **a)** Admin-Oberfläche für Termine: Kalender, Produktionszeiten und ein „Simulator“ (Termin für ein Datum
  ausprobieren) in der Administration, dazu die Rechte. Danach pflegst du die echten Werte selbst. Gleichzeitig wird
  der Admin geduzt (Admin-Design 1.8.3).
- **b)** Versandpauschale je Position bei unterschiedlichen Produktionszeiten (deine Idee zu Frage 4): Wenn Positionen
  getrennt verschickt werden, kommt je Lieferung eine Versandpauschale dazu. Dazu brauche ich vorher noch deine
  Regeln (eine Rückfrage folgt).
- **c)** Erst einmal nichts Neues, Testphase abwarten.
*Empfehlung: a*, damit du die Termine ohne Hilfe pflegen kannst; b danach.

## Direkt bei dir (Runde 34)
Nichts offen: Es steht weder eine Vertragsänderung noch eine neue Version zur Freigabe an.

*Antworten des Benutzers (Runde 34, über SW6 Fragebogen):* vec-34-1 **b**: Laufzeit Österreich 3 Werktage, umgesetzt und
auf main (Vectura 6958111). vec-34-2 **a**: Als Nächstes kommt die Admin-Oberfläche für Termine (Kalender,
Produktionszeiten, Simulator, Rechte); dabei wird der Admin geduzt. Branch `arbeitsplatz/termine` ist angelegt.

## V1 · Versand-Arbeitsplatz „Heute zu versenden“ (Konzept, 09.12.2026, Branch `arbeitsplatz/versand-arbeitsplatz`)
Auftrag umg-30-6 a. Bleibt bis nach der Mitarbeiter-Testphase auf dem Branch (kein Merge nach main). V2 (Label erzeugen) ist nicht dabei.

**Heute:** Sendungen werden in jeder Bestellung einzeln erfasst (Reiter „Sendungen“). Wer ein Dutzend Pakete versendet, öffnet ein Dutzend Bestellungen.

**Was kommt in die Liste**
- Positionen, die in Ordo auf **„Versandbereit“** stehen (Status `ready_to_ship`) und noch eine **offene Menge** haben (bestellte Menge minus bereits versendete, ohne stornierte Sendungen).
- Vectura liest Ordo **nur lesend und lose gekoppelt** (SQL auf `ld_ordo_position`, nur wenn die Tabelle existiert; keine Klassen, keine Fremdschlüssel). Ohne Ordo ist die Liste leer mit Erklärung. Keine Vertragsänderung nötig.
- Je Zeile (gruppiert nach Bestellung): Bestellnummer, Positionsnummer „Best.-Nr. - Pos.“, Kunde, Ziel (PLZ, Ort, Land), Versandart, **Liefertermin** (Position: `payload.ldDeliveryDate`; die Bestellung zeigt den dringendsten = frühesten Termin ihrer Positionen), offene Menge.
- **Dringlichkeit** wie Ü4: überfällig / heute / morgen / später / ohne Termin; sortiert danach.

**Bereiche (Reiter, Rahmen `lv-workspace-frame`)**
| Reiter | Inhalt |
|---|---|
| Zu versenden | versandbereite Positionen, **ohne** Abholung, nach Liefertermin |
| Abholung | versandbereite Positionen mit Versandart Abholung (getrennt, kein Paket; nur Anzeige, siehe Frage vec-V1-2) |
| Heute versendet | Sendungen von heute (Kontrolle, Nummern, mit Link zur Bestellung) |

**Aktionen**
- **Sendung direkt aus der Liste:** je Bestellung Sendungsnummer(n) und Paketdienst eintragen, „Als versendet melden“. Das ruft dieselbe Funktion wie der Reiter „Sendungen“ in der Bestellung (`registerExternal`, Quelle `manual`); V3 schaltet Ordo danach auf „Komplett versendet“ bzw. „Teilweise versendet“. Doppelklick-sicher über `externalId`.
- **Sammelaktion:** Häkchen je Position bzw. Bestellung, „Gewählte als versendet melden“: je Bestellung **eine** Sendung mit den gewählten Positionen (volle offene Menge). Fehler je Bestellung getrennt gemeldet, die übrigen laufen durch.
- **Mail an den Kunden:** Häkchen „Kunden benachrichtigen“ wie bisher, Vorgabe aus (Entscheidung 3 c, Runde 9). Siehe Frage vec-V1-1.
- Filter und Suche (Bestellnummer, Kunde, Ort) bleiben in der Adresse gespeichert; Sprung „In Ordo öffnen“ (Ü1) je Zeile.

**Rechte:** Liste mit `ld_vectura.viewer`; Melden braucht zusätzlich `order:update` (wie heute). Es gibt keine neuen Rechte. EK-Daten kommen nicht vor.

**Rahmen:** `lv-workspace-frame` aus ld-admin-design (Route `/versand`, Umschalter zu Ordo/Proba/Opus, Guard); Menüpunkt „Arbeitsplatz Versand“ in „Versand“.

### Offene Fragen (V1)
**vec-V1-1 Mail an den Kunden beim Melden aus der Liste?**
*Hintergrund:* Von Hand erfasste Sendungen verschicken heute nur mit Häkchen eine Mail „Ihre Sendung ist unterwegs“. Im Versand-Arbeitsplatz ist das der Normalfall, nicht die Ausnahme.
- **a)** Häkchen je Bestellung, Vorgabe **an**, wenn eine Sendungsnummer eingetragen ist (ohne Nummer aus). Der Kunde bekommt die Nummer automatisch; abschaltbar.
- **b)** Häkchen wie heute, Vorgabe **aus**. Sicher, aber die Mail wird leicht vergessen.
- **c)** Immer Mail, ohne Häkchen.
*Empfehlung:* a).

**vec-V1-2 Was passiert mit „Abholung“ im Arbeitsplatz?**
*Hintergrund:* Abholung braucht kein Paket; die Mail „Abholbereit“ kommt aus Opus.
- **a)** Nur anzeigen (eigener Reiter), damit nichts untergeht; Abschluss weiter in Opus/Ordo.
- **b)** Zusätzlich Knopf „Abgeholt“, der die Positionen auf „Komplett versendet“ stellt. Braucht eine Ordo-Aktion (Vertragsabsprache, Freigabe nötig).
- **c)** Gar nicht anzeigen.
*Empfehlung:* a); b) nach der Testphase, wenn sich zeigt, dass es gebraucht wird.

**vec-V1-3 Welche Positionen zählen als „heute“?**
*Hintergrund:* Der Liefertermin ist der Zustelltermin; der Versand muss je Paketdienst früher raus (Laufzeit).
- **a)** Alle versandbereiten Positionen zeigen, nach Liefertermin sortiert, Überfällige und „heute/morgen“ farbig. Nichts geht verloren.
- **b)** Nur Positionen mit Liefertermin bis morgen. Übersichtlicher, aber Spätere fehlen in der Liste.
*Empfehlung:* a); Filter „nur bis morgen“ ist ein Klick.

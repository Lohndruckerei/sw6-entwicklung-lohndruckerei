# Bereinigung LD-DEV: Einordnung aller betroffenen Tabellen

Stand: 2026-12-20, Zeilenzahlen per `SELECT COUNT(*)` gelesen (andere Sitzungen arbeiten weiter, die Zahlen schwanken).
Entwurf, noch nichts ausgeführt. Dazu gehören `bereinigen.sql`, `produkte-loeschen.txt` (47 Artikel-IDs),
`bestellungen-loeschen.txt` (28 Bestell-IDs) und `medien-loeschen.txt` (158 Medien-IDs).

Einordnung: **Einstellung bleibt** / **Vorgang löschen** / **Stammdaten filtern** (nur Zeilen löschen, die nicht zu den
Artikeln SW10001, SW10100, SBX-TEST-1 gehören) / **unklar** (Frage an die Plugin-Sitzung, im SQL nicht enthalten).

## Befunde, die die Reihenfolge bestimmen
- `DELETE /api/order/{id}` **kaskadiert** (OrderDefinition: CascadeDelete auf Kunde, Adressen, Lieferungen, Positionen, Transaktionen, Tags),
  scheitert aber, solange ein Beleg existiert: `document.order_id` ist ein FK mit **RESTRICT** (`documents` hat in der Definition kein CascadeDelete).
  Darum löscht das SQL zuerst die Belege und dann die Bestellungen per `DELETE FROM order` (die FK-Kaskaden der Plugins greifen dabei mit:
  Ordo, Opus, Proba, Vectura, Mensura-Positionen, Mollie). Der API-Weg über `bestellungen-loeschen.txt` geht nur, wenn die Belege vorher weg sind.
- `ld_mensura_product_profile_material` verweist mit **RESTRICT** auf Kalkulation und Material. Darum entfernt das SQL zuerst die Profile der zu löschenden
  Artikel und erst danach Kalkulationen und Materialien. Die Artikel selbst folgen danach über die Admin-API.
- `ld_ordo_position` verweist mit RESTRICT auf `ld_ordo_stage`; Positionen fallen vorher mit der Bestellung weg, Stufen bleiben.
- Alle 50 Artikel sind Hauptartikel (keine Varianten). Die 3 behaltenen Artikel nutzen 2 Kalkulationen, 10 Materialien, 51 Optionswerte (mit 9 Gruppen, 2 Sets).
  SBX-TEST-1 hat kein Mensura-Profil, nur eine Zuordnung zum Sandbox-Lieferanten (`ld_supplier_product`).
- Medien: 86 private Medien (Belege, Etiketten) und 72 Artikelbilder, die nur gelöschte Artikel nutzen. Löschen nur über die Admin-API.

## LdMensura (ld_mensura_)

| Tabelle | Zeilen | Einordnung | Begründung |
|---|---:|---|---|
| `ld_mensura_accessory_rule` | 0 | Stammdaten filtern | Zubehörregel mit Material/Optionswert/Artikel-Bezug; nur wenn alle Bezüge behalten (Kaskade) |
| `ld_mensura_accessory_rule_translation` | 0 | Stammdaten filtern | Übersetzung zur Zubehörregel |
| `ld_mensura_calculation` | 30 | Stammdaten filtern | Kalkulation; bleibt nur, wenn ein Profil der drei Artikel sie nutzt (product_profile_material) |
| `ld_mensura_calculation_material` | 120 | Stammdaten filtern | Zuordnung Kalkulation/Material; nur Zeilen mit behaltener Kalkulation und behaltenem Material |
| `ld_mensura_calculation_option_value` | 509 | Stammdaten filtern | Zuordnung Kalkulation/Optionswert; folgt per Kaskade Kalkulation, Material und Optionswert |
| `ld_mensura_customer_group_rule` | 0 | Stammdaten filtern | Kundengruppen-Aufschlag je Kalkulation; folgt der Kalkulation (Kaskade) |
| `ld_mensura_customer_group_tier` | 117 | Stammdaten filtern | Kundengruppen-Staffelpreise je Material/Kalkulation; nur für behaltene Materialien/Kalkulationen |
| `ld_mensura_feature` | 1 | Einstellung bleibt | Merkmal-Definition (Typ, Einheit); nicht artikelbezogen |
| `ld_mensura_feature_translation` | 2 | Einstellung bleibt | Übersetzung zum Merkmal |
| `ld_mensura_feature_value` | 10 | Stammdaten filtern | Merkmalswerte je Material/Optionswert/Profil; folgen den behaltenen Datensätzen (Kaskade) |
| `ld_mensura_logistics_rule` | 0 | Stammdaten filtern | Logistikregel je Kalkulation/Material/Optionswert; folgt per Kaskade |
| `ld_mensura_material` | 120 | Stammdaten filtern | Material; bleibt nur, wenn ein Profil der drei Artikel es nutzt |
| `ld_mensura_material_translation` | 240 | Stammdaten filtern | Übersetzung zum Material (Kaskade) |
| `ld_mensura_option_group` | 15 | Stammdaten filtern | Optionsgruppe; bleibt, wenn sie einen behaltenen Optionswert, eine behaltene Option-Set-Zuordnung oder eine Profil-Option hat |
| `ld_mensura_option_group_translation` | 30 | Stammdaten filtern | Übersetzung zur Optionsgruppe (Kaskade) |
| `ld_mensura_option_set` | 30 | Stammdaten filtern | Optionsset; bleibt, wenn eine behaltene Kalkulation, ein behaltenes Material oder ein behaltener Optionswert darauf zeigt |
| `ld_mensura_option_set_group` | 150 | Stammdaten filtern | Zuordnung Set/Gruppe; folgt Set und Gruppe (Kaskade) |
| `ld_mensura_option_value` | 109 | Stammdaten filtern | Optionswert; bleibt nur, wenn eine behaltene Kalkulation (calculation_option_value) oder ein Profil ihn nutzt |
| `ld_mensura_option_value_translation` | 218 | Stammdaten filtern | Übersetzung zum Optionswert (Kaskade) |
| `ld_mensura_order_line_item` | 27 | Vorgang löschen | Konfiguration/Kalkulation je Bestellposition (FK auf order_line_item, Kaskade); wird mit der Bestellung gelöscht |
| `ld_mensura_order_line_item_logistics` | 27 | Vorgang löschen | Logistik-Aufteilung je Bestellposition (Kaskade) |
| `ld_mensura_price_table` | 0 | Stammdaten filtern | Preistabelle je Kalkulation/Material; folgt per Kaskade |
| `ld_mensura_price_table_row` | 0 | Stammdaten filtern | Zeilen der Preistabelle (Kaskade) |
| `ld_mensura_product_profile` | 48 | Stammdaten filtern | Konfigurator-Profil je Artikel (FK product, Kaskade); nur die der drei Artikel bleiben |
| `ld_mensura_product_profile_material` | 83 | Stammdaten filtern | Material-Zuordnung je Profil; bestimmt, welche Kalkulationen/Materialien bleiben |
| `ld_mensura_product_profile_option` | 16 | Stammdaten filtern | Optionsgruppen-Zuordnung je Profil; bestimmt behaltene Gruppen/Werte |
| `ld_mensura_use_case` | 0 | Stammdaten filtern | Verwendungszweck (Stammdaten, derzeit leer); Bezug nur über Zuordnung zu Profil/Material |
| `ld_mensura_use_case_assignment` | 0 | Stammdaten filtern | Zuordnung Verwendungszweck/Profil/Material (Kaskade) |
| `ld_mensura_use_case_translation` | 0 | Stammdaten filtern | Übersetzung zum Verwendungszweck |

## LdOpus (ld_opus_)

| Tabelle | Zeilen | Einordnung | Begründung |
|---|---:|---|---|
| `ld_opus_change_log` | 86 | Einstellung bleibt | Änderungsprotokoll der Einstellungen (subject_type nur station/process/routing_rule/setting_type/user_stations), kein Bezug zu Bestellungen |
| `ld_opus_gang` | 1 | Vorgang löschen | Nutzen (Gang) je Bestellung, kein FK; wird gelöscht |
| `ld_opus_gang_job` | 3 | Vorgang löschen | Zuordnung Nutzen/Auftrag, kein FK |
| `ld_opus_job` | 15 | Vorgang löschen | Produktionsauftrag je Bestellposition (FK order, Kaskade) |
| `ld_opus_job_file` | 30 | Vorgang löschen | Dateien je Produktionsauftrag (Kaskade); Dateien liegen unter files/ld-proba/handover |
| `ld_opus_job_kind` | 2 | Einstellung bleibt | Auftragsarten (Stammdaten/Einstellung) |
| `ld_opus_job_step` | 48 | Vorgang löschen | Arbeitsschritte je Auftrag (Kaskade) |
| `ld_opus_line_item_closed` | 22 | Vorgang löschen | Vermerk abgeschlossene Bestellposition (line_item_id/order_id, kein FK) |
| `ld_opus_log` | 139 | Vorgang löschen | Auftragsprotokoll (Kaskade über job_id) |
| `ld_opus_process` | 9 | Einstellung bleibt | Prozesse (Einstellung) |
| `ld_opus_routing_rule` | 16 | Einstellung bleibt | Routing-Regeln (Einstellung) |
| `ld_opus_setting_type` | 16 | Einstellung bleibt | Einstelltypen (Einstellung) |
| `ld_opus_shipment_group` | 0 | Vorgang löschen | Versandgruppe je Bestellung, kein FK; wird gelöscht |
| `ld_opus_station` | 17 | Einstellung bleibt | Stationen (Einstellung) |
| `ld_opus_station_user` | 17 | Einstellung bleibt | Zuordnung Benutzer/Station (Einstellung, Benutzer bleiben) |

## LdOrdo (ld_ordo_)

| Tabelle | Zeilen | Einordnung | Begründung |
|---|---:|---|---|
| `ld_ordo_archive_file` | 0 | Vorgang löschen | Archivdateien je Bestellung (kein FK); zugehörige Dateien im Dateisystem |
| `ld_ordo_calendar_entry` | 1 | Einstellung bleibt | Kalender (Feiertage/Betriebsferien) |
| `ld_ordo_charge` | 0 | Vorgang löschen | Berechnungen/Zuschläge je Bestellung (kein FK) |
| `ld_ordo_complaint` | 4 | Vorgang löschen | Reklamation (FK ld_ordo_order, Kaskade) |
| `ld_ordo_complaint_comment` | 4 | Vorgang löschen | Kommentar zur Reklamation (Kaskade) |
| `ld_ordo_complaint_history` | 19 | Vorgang löschen | Verlauf der Reklamation (Kaskade) |
| `ld_ordo_complaint_media` | 0 | Vorgang löschen | Medien der Reklamation (Kaskade); Medien selbst über Medien-API |
| `ld_ordo_complaint_position` | 4 | Vorgang löschen | Positionen der Reklamation (Kaskade) |
| `ld_ordo_complaint_upload` | 0 | Vorgang löschen | Chunk-Uploads zu Reklamationen (kein FK); Dateien unter files/ld-ordo/complaint-upload |
| `ld_ordo_event` | 587 | Vorgang löschen | Ereignisprotokoll je Bestellung (Kaskade); alle Zeilen haben ordo_order_id |
| `ld_ordo_inquiry` | 0 | Vorgang löschen | Kundenanfragen zu Bestellungen (kein FK) |
| `ld_ordo_offer` | 0 | Vorgang löschen | Angebote mit Positionen/Artikel-IDs (kein FK) |
| `ld_ordo_order` | 28 | Vorgang löschen | Ordo-Vorgang je Bestellung (FK order, Kaskade) |
| `ld_ordo_position` | 30 | Vorgang löschen | Ordo-Position je Bestellposition (Kaskade); verweist mit RESTRICT auf ld_ordo_stage, daher zuerst löschen |
| `ld_ordo_return` | 0 | Vorgang löschen | Retouren (kein FK) |
| `ld_ordo_role` | 6 | Einstellung bleibt | Verknüpfung Rolle/Ordo-Rechte (Rollen bleiben) |
| `ld_ordo_stage` | 31 | Einstellung bleibt | Stufen (Einstellung) |
| `ld_ordo_stage_translation` | 62 | Einstellung bleibt | Übersetzung zur Stufe |
| `ld_ordo_stage_trigger` | 34 | Einstellung bleibt | Stufen-Auslöser (Einstellung) |
| `ld_ordo_station` | 56 | Einstellung bleibt | Stationen (Einstellung) |
| `ld_ordo_supplier_order` | 4 | Vorgang löschen | Lieferantenbestellung (Kaskade über ordo_order) |
| `ld_ordo_supplier_reply` | 4 | Vorgang löschen | Lieferantenantwort (kein FK; supplier_order_id) |
| `ld_ordo_task` | 9 | Vorgang löschen | Aufgaben (Kaskade über ordo_order); alle Zeilen haben ordo_order_id |
| `ld_ordo_text_template` | 7 | Einstellung bleibt | Textvorlagen (Einstellung) |
| `ld_ordo_workspace` | 6 | Einstellung bleibt | Arbeitsplätze (Einstellung) |
| `ld_ordo_workspace_role` | 36 | Einstellung bleibt | Arbeitsplatz/Rolle (Einstellung) |
| `ld_ordo_workspace_station` | 50 | Einstellung bleibt | Arbeitsplatz/Station (Einstellung) |

## LdPartnerportal (ld_partnerportal_)

| Tabelle | Zeilen | Einordnung | Begründung |
|---|---:|---|---|
| `ld_partnerportal_address` | 0 | Einstellung bleibt | Adressbuch je Kunde/Firma (Kundenstammdaten, Kunden bleiben) |
| `ld_partnerportal_checkout` | 0 | Vorgang löschen | Zwischenstand Portal-Bestellung (Token, Daten, Lieferschein); warenkorbähnlich |
| `ld_partnerportal_commission` | 0 | unklar | Kommission (Name/Referenz/Adresse je Firma): Stammdaten der Firma oder Vorgangsdaten? Frage an Partnerportal-Sitzung: Sollen Kommissionen bleiben (nur ihre Zuordnungen zu Bestellungen fallen weg) oder ganz gelöscht werden? |
| `ld_partnerportal_commission_assignment` | 0 | Vorgang löschen | Zuordnung Kommission/Bestellung/Position (order_id, kein FK) |
| `ld_partnerportal_commission_log` | 0 | unklar | Protokoll zur Kommission: folgt der Entscheidung zur Kommission (siehe dort) |
| `ld_partnerportal_company` | 4 | Einstellung bleibt | Firma (Kundenverbund; Kunden bleiben) |
| `ld_partnerportal_member` | 4 | Einstellung bleibt | Mitglied der Firma (Kunde, Rolle) |
| `ld_partnerportal_sender` | 0 | Einstellung bleibt | Absenderadressen je Firma (Stammdaten) |

## LdPecunia (ld_pecunia_)

| Tabelle | Zeilen | Einordnung | Begründung |
|---|---:|---|---|
| `ld_pecunia_customer_block` | 1 | unklar | Kundensperre wegen Mahnung (Bezug dunning_id und customer_id). Frage an Pecunia-Sitzung: Soll die Sperre entfallen, wenn die zugehörige Mahnung gelöscht wird (Vorgang), oder ist sie Kundenstatus und bleibt? |
| `ld_pecunia_dunning` | 17 | Vorgang löschen | Mahnvorgang je Rechnung (order_id, kein FK) |
| `ld_pecunia_dunning_level` | 3 | Einstellung bleibt | Mahnstufen (Einstellung) |
| `ld_pecunia_dunning_notice` | 6 | Vorgang löschen | Mahnschreiben (document_id, kein FK) |
| `ld_pecunia_export` | 0 | Vorgang löschen | Buchhaltungsexport (Beleg-/Gutschriftszahlen, Inhalt) |
| `ld_pecunia_export_item` | 0 | Vorgang löschen | Positionen des Exports |
| `ld_pecunia_holiday` | 132 | Einstellung bleibt | Feiertage (Einstellung) |
| `ld_pecunia_op_import` | 0 | Vorgang löschen | Import offene-Posten-Liste (Zahlungsabgleich) |
| `ld_pecunia_payment_term` | 2 | Einstellung bleibt | Zahlungsbedingungen je Zahlart (Einstellung) |
| `ld_pecunia_settlement` | 1 | Vorgang löschen | Gutschrift/Erstattung zu Reklamation/Bestellung (kein FK) |
| `ld_pecunia_settlement_position` | 1 | Vorgang löschen | Positionen der Gutschrift |
| `ld_pecunia_surcharge` | 0 | Einstellung bleibt | Zahlartzuschläge (Einstellung) |

## LdProba (ld_proba_)

| Tabelle | Zeilen | Einordnung | Begründung |
|---|---:|---|---|
| `ld_proba_acknowledgement` | 2 | Vorgang löschen | Bestätigung zu Upload/Datei (Kaskade über artwork_file) |
| `ld_proba_approval` | 1 | Vorgang löschen | Freigabe zur Druckdatei (Kaskade über artwork) |
| `ld_proba_artwork` | 27 | Vorgang löschen | Druckdaten-Vorgang je Bestellposition (FK order, Kaskade); Dateien unter files/ld-proba/artwork |
| `ld_proba_artwork_file` | 28 | Vorgang löschen | Druckdatei-Versionen (Kaskade) |
| `ld_proba_check_item` | 289 | Vorgang löschen | Prüfpunkte je Datei (Kaskade) |
| `ld_proba_check_profile` | 3 | Einstellung bleibt | Prüfprofile (Einstellung); zwei der drei Profile zeigen auf behaltene Kalkulation/Material |
| `ld_proba_handover` | 16 | Vorgang löschen | Übergaben an Produktion/Lieferant (Kaskade); Dateien unter files/ld-proba/handover |
| `ld_proba_log` | 262 | Vorgang löschen | Protokoll je Druckdatei/Upload (Kaskade) |
| `ld_proba_message` | 20 | Vorgang löschen | Nachrichten zur Druckdatei (Kaskade) |
| `ld_proba_message_block` | 7 | Einstellung bleibt | Textbausteine (Einstellung) |
| `ld_proba_message_block_translation` | 14 | Einstellung bleibt | Übersetzung zum Textbaustein |
| `ld_proba_upload` | 39 | Vorgang löschen | Chunk-Uploads (kein FK); Dateien unter files/ld-proba/upload |

## LdLieferLotse (ld_supplier_)

| Tabelle | Zeilen | Einordnung | Begründung |
|---|---:|---|---|
| `ld_supplier` | 3 | Einstellung bleibt | Lieferanten (bleiben) |
| `ld_supplier_address` | 0 | Einstellung bleibt | Lieferantenadresse |
| `ld_supplier_contact` | 0 | Einstellung bleibt | Lieferantenkontakt |
| `ld_supplier_interface` | 4 | Einstellung bleibt | Schnittstelle zum Lieferanten (Einstellung) |
| `ld_supplier_material` | 113 | Stammdaten filtern | Material-Zuordnung je Lieferant (material_id ohne FK); nur Zeilen für behaltene Materialien, sonst verwaist |
| `ld_supplier_message` | 4 | Vorgang löschen | Ein-/Ausgangsnachrichten der Lieferanten (order_id, kein FK); Dateien unter files/lieferlotse/*/archive|error|inbox |
| `ld_supplier_product` | 1 | Stammdaten filtern | Zuordnung Lieferant/Artikel (FK product, Kaskade); bleibt für SBX-TEST-1 (Sandbox-Lieferant) |
| `ld_supplier_website` | 2 | Einstellung bleibt | Webseiten/Zugänge des Lieferanten |

## LdVectura (ld_vectura_)

| Tabelle | Zeilen | Einordnung | Begründung |
|---|---:|---|---|
| `ld_vectura_calendar` | 2 | Einstellung bleibt | Kalender |
| `ld_vectura_carrier` | 6 | Einstellung bleibt | Versanddienstleister |
| `ld_vectura_damage_report` | 0 | Vorgang löschen | Transportschaden je Bestellung (kein FK) |
| `ld_vectura_format_tier` | 44 | Einstellung bleibt | Formatstaffel Versandtarif |
| `ld_vectura_production_profile` | 16 | Einstellung bleibt | Produktionsprofile je Quelle |
| `ld_vectura_return_receipt` | 0 | Vorgang löschen | Retoureneingang (order_id, return_id, kein FK) |
| `ld_vectura_shipment` | 16 | Vorgang löschen | Sendung je Bestellung (FK order, Kaskade); label_media_id zeigt auf private Medien |
| `ld_vectura_shipping_cost` | 0 | Vorgang löschen | Versandkosten je Bestellung (kein FK) |
| `ld_vectura_source` | 2 | Einstellung bleibt | Versandquellen |
| `ld_vectura_source_carrier` | 5 | Einstellung bleibt | Quelle/Dienstleister |
| `ld_vectura_tariff` | 4 | Einstellung bleibt | Versandtarife |
| `ld_vectura_zone` | 4 | Einstellung bleibt | Zonen |
| `ld_vectura_zone_country` | 4 | Einstellung bleibt | Zone/Land |

## MolliePayments (mollie_, Fremdplugin)

| Tabelle | Zeilen | Einordnung | Begründung |
|---|---:|---|---|
| `mollie_refund` | 0 | Vorgang löschen | Zahlungs-/Erstattungsvorgang zu Bestellungen/Kunden (Fremdplugin) |
| `mollie_refund_item` | 0 | Vorgang löschen | Zahlungs-/Erstattungsvorgang zu Bestellungen/Kunden (Fremdplugin) |
| `mollie_session_payments` | 0 | Vorgang löschen | Zahlungs-/Erstattungsvorgang zu Bestellungen/Kunden (Fremdplugin) |
| `mollie_subscription` | 0 | Vorgang löschen | Zahlungs-/Erstattungsvorgang zu Bestellungen/Kunden (Fremdplugin) |
| `mollie_subscription_address` | 0 | Vorgang löschen | Zahlungs-/Erstattungsvorgang zu Bestellungen/Kunden (Fremdplugin) |
| `mollie_subscription_history` | 0 | Vorgang löschen | Zahlungs-/Erstattungsvorgang zu Bestellungen/Kunden (Fremdplugin) |

## Shopware-Kerntabellen mit Bestellungs- oder Artikelbezug

| Tabelle | Zeilen | Einordnung | Begründung |
|---|---:|---|---|
| `order` | 114 | Vorgang löschen | Bestellung; DELETE kaskadiert (DB und OrderDefinition CascadeDelete) auf order_address, order_customer, order_delivery(+position), order_line_item, order_transaction, order_tag und die Plugin-Tabellen mit FK |
| `order_address` | 114 | Vorgang löschen | Kaskade |
| `order_customer` | 114 | Vorgang löschen | Kaskade (Kunde selbst bleibt) |
| `order_delivery` | 114 | Vorgang löschen | Kaskade |
| `order_delivery_position` | 124 | Vorgang löschen | Kaskade über order_line_item |
| `order_line_item` | 149 | Vorgang löschen | Kaskade |
| `order_line_item_download` | 0 | Vorgang löschen | Kaskade |
| `order_tag` | 0 | Vorgang löschen | Kaskade (Tag selbst bleibt) |
| `order_transaction` | 114 | Vorgang löschen | Kaskade |
| `order_transaction_capture` | 0 | Vorgang löschen | Kaskade |
| `order_transaction_capture_refund` | 0 | Vorgang löschen | Kaskade |
| `order_transaction_capture_refund_position` | 0 | Vorgang löschen | Kaskade |
| `document` | 58 | Vorgang löschen | Beleg; FK auf order mit RESTRICT, muss VOR der Bestellung gelöscht werden (deshalb auch kein reiner API-Weg ohne Vorlauf) |
| `document_file` | 0 | Vorgang löschen | Kaskade über document |
| `document_base_config` | 14 | Einstellung bleibt | Beleg-Einstellungen/Nummernkreis-Zuordnung |
| `document_type` | 15 | Einstellung bleibt | Belegarten |
| `cart` | 0 | Vorgang löschen | Warenkörbe (gespeicherte); derzeit leer |
| `sales_channel_api_context` | 21 | Vorgang löschen | Kontexte (Sitzungen/Warenkorb-Token) der Storefront; löschbar, meldet nur Storefront-Kunden ab; optional, im Skript auskommentiert |
| `customer` | 7 | Einstellung bleibt | Kunden bleiben; die Zähler order_count, order_total_amount, last_order_date sind abgeleitet und stehen im Skript als optionales UPDATE |
| `customer_address` | 7 | Einstellung bleibt | Kunden bleiben |
| `customer_wishlist` | 0 | Vorgang löschen | Merkzettel (leer) |
| `customer_wishlist_product` | 0 | Stammdaten filtern | Merkzettel-Zeilen (leer) |
| `state_machine_history` | 199 | Vorgang löschen | Statusverlauf; Einträge nur zu order/order_transaction/order_delivery und ld_ordo_position |
| `log_entry` | 1870 | Vorgang löschen | Systemprotokoll (Mail-, Login-, Ordo-Ereignisse, Medien-Uploads); Sicherung vorher, siehe Skript-Kopf |
| `messenger_messages` | 0 | Vorgang löschen | Warteschlange (Nachrichtenversand) inkl. Fehlerwarteschlange; derzeit leer. Geplante Aufgaben werden vom Scheduler neu eingereiht (scheduled_task status "scheduled") |
| `messenger_stats` | 21 | Einstellung bleibt | Statistik der Warteschlange |
| `scheduled_task` | 46 | Einstellung bleibt | Geplante Aufgaben (Einstellung/Betrieb) |
| `version` | 86 | Vorgang löschen | Versionen (alle aus Bestellungs-Bearbeitungen, 0 fremde); live-Version steht nicht in der Tabelle |
| `version_commit` | 86 | Vorgang löschen | Kaskade über version |
| `version_commit_data` | 636 | Vorgang löschen | Kaskade; alle Zeilen sind order*-Entitäten |
| `increment` | 65 | Einstellung bleibt | Zähler Nachrichtenwarteschlange/Benachrichtigungen (Betrieb) |
| `refresh_token` | 664 | Einstellung bleibt | API-Tokens der Admin-Anmeldung; löschen würde Anmeldungen beenden |
| `number_range_state` | 8 | Einstellung bleibt | Stand der Nummernkreise; bleibt, Bestellnummern laufen weiter |
| `number_range` | 14 | Einstellung bleibt | Nummernkreise |
| `product` | 50 | Stammdaten filtern | Artikel; 3 behalten (SW10001, SW10100, SBX-TEST-1), alle ohne Varianten (parent_id leer); Löschen über Admin-API |
| `product_translation` | 99 | Stammdaten filtern | Kaskade (API) |
| `product_media` | 80 | Stammdaten filtern | Kaskade (API) |
| `product_visibility` | 50 | Stammdaten filtern | Kaskade |
| `product_category` | 173 | Stammdaten filtern | Kaskade |
| `product_category_tree` | 427 | Stammdaten filtern | Kaskade |
| `product_property` | 10 | Stammdaten filtern | Kaskade |
| `product_search_keyword` | 396 | Stammdaten filtern | Kaskade |
| `product_keyword_dictionary` | 276 | Einstellung bleibt | Suchwörterbuch (abgeleitet, wird nicht pro Artikel gepflegt); bleibt, ungenutzte Wörter schaden nicht |
| `product_price` | 0 | Stammdaten filtern | Kaskade (leer) |
| `product_review` | 0 | Stammdaten filtern | Kaskade (leer) |
| `product_cross_selling` | 0 | Stammdaten filtern | Kaskade (leer) |
| `product_download` | 0 | Stammdaten filtern | Kaskade (leer) |
| `product_stream` | 0 | Einstellung bleibt | Dynamische Produktgruppen (leer, Einstellung) |
| `product_manufacturer` | 2 | Einstellung bleibt | Hersteller bleiben (Stammdaten, nicht artikelbezogen) |
| `property_group_option` | 7 | Einstellung bleibt | Eigenschaftswerte bleiben (nur Verknüpfung product_property fällt weg) |
| `seo_url` | 127 | Stammdaten filtern | SEO-URLs der Artikel (route frontend.detail.page); die API-Löschung entfernt sie; nach dem Lauf prüfen, siehe Skript-Fuß |
| `media` | 235 | Stammdaten filtern | Medien; Artikel- und Belegmedien nur über Admin-API löschen (entfernt Datei und Vorschaubilder). Liste medien-loeschen.txt: 86 private (Belege, Sendeetiketten) und 72 Artikelbilder, die nur gelöschte Artikel nutzen |
| `media_thumbnail` | 405 | Stammdaten filtern | Kaskade über media |
| `media_translation` | 235 | Stammdaten filtern | Kaskade über media |
| `category` | 148 | Einstellung bleibt | Kategorien bleiben |
| `promotion` | 0 | Einstellung bleibt | Aktionen (leer) |
| `newsletter_recipient` | 0 | Einstellung bleibt | leer |
| `import_export_log` | 0 | Vorgang löschen | leer |
| `import_export_file` | 0 | Vorgang löschen | leer |
| `webhook_event_log` | 0 | Vorgang löschen | leer |

## Dateisystem und außerhalb der Datenbank (Container /var/www/html)

| Ort | Einordnung | Begründung |
|---|---|---|
| `files/ld-proba/upload` | Vorgang löschen | Hochgeladene Druckdaten (Chunks); Inhalt entfernen, Ordner behalten |
| `files/ld-proba/artwork` | Vorgang löschen | Druckdateien je Bestellung |
| `files/ld-proba/handover` | Vorgang löschen | Übergabedateien (auch von ld_opus_job_file genutzt) |
| `files/ld-ordo/complaint-upload` | Vorgang löschen | Reklamations-Uploads (derzeit leer) |
| `files/lieferlotse/*/archive, */error, */inbox` | Vorgang löschen | Lieferanten-Nachrichten/Bestätigungen, nur Dateien; die Ordner je Lieferant (COMDATEK, D-100 … SANDBOX) bleiben |
| `files/media (privat)` | Stammdaten filtern | Private Medien (Belege, Etiketten) – nur über Admin-API löschen (medien-loeschen.txt), nicht von Hand |
| `public/media` | Stammdaten filtern | Öffentliche Medien (Artikelbilder) – nur über Admin-API, nicht von Hand |
| `MailCatcher (Container, Port 1080)` | Vorgang löschen | Abgefangene Mails: DELETE http://ld-dev.lan:1080/messages (nur auf Wunsch) |

## Zusammenfassung (Tabellen je Einordnung)

| Einordnung | Plugin-Tabellen | Kerntabellen und Dateien |
|---|---:|---:|
| Vorgang löschen | 56 | 26 Kerntabellen + 6 Orte im Dateisystem |
| Stammdaten filtern | 27 | 17 Kerntabellen + 2 Medienordner |
| Einstellung bleibt | 44 | 17 Kerntabellen |
| unklar | 3 | 0 |

## Unklare Tabellen und Fragen
| Plugin | Tabelle | Frage an die Plugin-Sitzung |
|---|---|---|
| Partnerportal | `ld_partnerportal_commission` (3 Zeilen max., derzeit leer) | Sind Kommissionen Stammdaten der Firma (bleiben, nur die Zuordnungen zu Bestellungen fallen weg) oder Vorgangsdaten (ganz löschen)? |
| Partnerportal | `ld_partnerportal_commission_log` | Folgt der Antwort zur Kommission. |
| Pecunia | `ld_pecunia_customer_block` (1 Zeile) | Soll die Kundensperre wegen Mahnung entfallen, wenn ihre Mahnung gelöscht wird, oder ist sie Kundenstatus und bleibt? Ohne Antwort bleibt der Kunde gesperrt. |

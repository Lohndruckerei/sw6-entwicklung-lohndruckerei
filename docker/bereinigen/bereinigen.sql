-- =====================================================================================
-- Bereinigung des Testsystems LD-DEV für einen sauberen Testbeginn (Entwurf 2026-12-20)
-- =====================================================================================
-- Nur für LD-DEV, nie für Live-Shops. Einordnung jeder Tabelle: siehe TABELLEN.md.
--
-- VORHER (Pflicht):
--   1. Vollständiger Dump nach docker/backups/ (Regel „Löschen nur bedenkenlos“, Protokolle erst sichern):
--        cd ~/projekte/sw6-entwicklung-lohndruckerei/docker
--        docker exec shopware mysqldump -uroot -proot --single-transaction shopware | gzip > backups/vor-bereinigung-JJJJ-MM-TT-HHMM.sql.gz
--   2. Dateien sichern (tar von files/ld-proba, files/lieferlotse, files/ld-ordo) oder bewusst verwerfen.
--   3. Sperre prüfen: docker/sw --status (kein Build/cache:clear läuft), andere Sitzungen informieren.
--
-- ABLAUF (Reihenfolge ist wichtig):
--   A. Dieses Skript einmal mit ROLLBACK am Ende laufen lassen, Zahlen im Prüfteil lesen,
--      dann ROLLBACK durch COMMIT ersetzen und erneut ausführen:
--        docker exec -i shopware mysql -uroot -proot --default-character-set=utf8mb4 shopware < bereinigen.sql
--   B. Artikel über die Admin-API löschen: produkte-loeschen.txt (47 IDs), je ID  DELETE /api/product/{id}
--      (räumt Übersetzungen, Medienzuordnungen, Preise, SEO-URLs ab). Das Skript hat die Mensura-Profile und
--      Lieferanten-Zuordnungen der Artikel schon entfernt, die Artikel selbst bleiben bis dahin stehen.
--   C. Medien über die Admin-API löschen: medien-loeschen.txt (158 IDs), je ID  DELETE /api/media/{id}
--      (erst NACH diesem Skript, weil document -> media mit RESTRICT verweist; entfernt auch Datei und Vorschaubilder).
--   D. Dateien der Plugins leeren (siehe TABELLEN.md, Abschnitt Dateisystem), danach docker/sw bin/console cache:clear.
--   Bestellungen: Das Skript löscht sie selbst (DELETE FROM `order` kaskadiert). bestellungen-loeschen.txt (28 IDs) ist die
--   Alternative für den API-Weg; der geht nur, wenn die Belege (document) vorher gelöscht sind (FK RESTRICT).
--
-- NICHT enthalten (Einstellungen, bleiben): Admin-Benutzer, Rollen, Kunden, Kalender, Stationen, Arbeitsplätze,
--   Zahlarten, Versandtarife, Mailvorlagen, Flows, Lieferanten, Prüfprofile, Startregeln, Regeln, Kategorien,
--   system_config, Nummernkreise (number_range_state: Bestellnummern laufen weiter).
-- Entscheidung Umgebung 20.12. (sauberer Testbeginn): Kundensperre aus Mahntest und Kommissionen werden mit gelöscht; Zähler zurückgesetzt.
-- Plugin-Tabellen haben keine FK zu Shopware außer den im Skript genutzten Kaskaden; „kein FK“ heißt: wird hier ausdrücklich gelöscht.
-- =====================================================================================

SET NAMES utf8mb4;
START TRANSACTION;

-- -------------------------------------------------------------------------------------
-- 0. Behaltene Daten bestimmen (Temporärtabellen, nur in dieser Sitzung)
-- -------------------------------------------------------------------------------------
-- Behaltene Artikel (alle Hauptartikel, keine Varianten)
CREATE TEMPORARY TABLE k_prod (id BINARY(16) PRIMARY KEY)
  SELECT id FROM product WHERE product_number IN ('SW10001', 'SW10100', 'SBX-TEST-1');

-- Mensura-Profile der behaltenen Artikel
CREATE TEMPORARY TABLE k_prof (id BINARY(16) PRIMARY KEY)
  SELECT id FROM ld_mensura_product_profile WHERE product_id IN (SELECT id FROM k_prod);

-- Kalkulationen und Materialien, die diese Profile nutzen
CREATE TEMPORARY TABLE k_calc (id BINARY(16) PRIMARY KEY)
  SELECT DISTINCT calculation_id AS id FROM ld_mensura_product_profile_material
  WHERE product_profile_id IN (SELECT id FROM k_prof) AND calculation_id IS NOT NULL;

CREATE TEMPORARY TABLE k_mat (id BINARY(16) PRIMARY KEY)
  SELECT DISTINCT material_id AS id FROM ld_mensura_product_profile_material
  WHERE product_profile_id IN (SELECT id FROM k_prof) AND material_id IS NOT NULL;
INSERT IGNORE INTO k_mat (id)
  SELECT DISTINCT material_id FROM ld_mensura_product_profile_option
  WHERE product_profile_id IN (SELECT id FROM k_prof) AND material_id IS NOT NULL;
-- Profilzeile mit material_id NULL = „alle Materialien der Kalkulation“ (SW10100: alu-3/4/6 mm; Hinweis Mensura 20.12.)
INSERT IGNORE INTO k_mat (id)
  SELECT DISTINCT cm.material_id FROM ld_mensura_calculation_material cm
  JOIN ld_mensura_product_profile_material pm ON pm.calculation_id = cm.calculation_id
  WHERE pm.product_profile_id IN (SELECT id FROM k_prof) AND pm.material_id IS NULL;

-- Optionswerte: die der behaltenen Kalkulationen (für Material leer oder behaltenes Material) und Vorgabewerte der Profile
CREATE TEMPORARY TABLE k_ov (id BINARY(16) PRIMARY KEY)
  SELECT DISTINCT option_value_id AS id FROM ld_mensura_calculation_option_value
  WHERE calculation_id IN (SELECT id FROM k_calc) AND option_value_id IS NOT NULL;
INSERT IGNORE INTO k_ov (id)
  SELECT DISTINCT default_value_id FROM ld_mensura_product_profile_option
  WHERE product_profile_id IN (SELECT id FROM k_prof) AND default_value_id IS NOT NULL;
-- Hinweis: ld_mensura_product_profile_option.value_ids (Liste von Optionswert-IDs) ist bei den drei Artikeln NULL.
-- Sollte ein behaltenes Profil dort IDs führen, müssten sie hier ergänzt werden (Prüfteil unten zeigt das an).

-- Optionssets der behaltenen Kalkulationen, Materialien und Optionswerte
CREATE TEMPORARY TABLE k_set (id BINARY(16) PRIMARY KEY)
  SELECT DISTINCT option_set_id AS id FROM ld_mensura_calculation
  WHERE id IN (SELECT id FROM k_calc) AND option_set_id IS NOT NULL;
INSERT IGNORE INTO k_set (id)
  SELECT DISTINCT option_set_id FROM ld_mensura_material
  WHERE id IN (SELECT id FROM k_mat) AND option_set_id IS NOT NULL;
INSERT IGNORE INTO k_set (id)
  SELECT DISTINCT option_set_id FROM ld_mensura_option_value
  WHERE id IN (SELECT id FROM k_ov) AND option_set_id IS NOT NULL;

-- Optionsgruppen: Gruppen der behaltenen Werte, der behaltenen Sets und der Profil-Optionen
CREATE TEMPORARY TABLE k_grp (id BINARY(16) PRIMARY KEY)
  SELECT DISTINCT option_group_id AS id FROM ld_mensura_option_value
  WHERE id IN (SELECT id FROM k_ov) AND option_group_id IS NOT NULL;
INSERT IGNORE INTO k_grp (id)
  SELECT DISTINCT option_group_id FROM ld_mensura_option_set_group
  WHERE option_set_id IN (SELECT id FROM k_set);
INSERT IGNORE INTO k_grp (id)
  SELECT DISTINCT option_group_id FROM ld_mensura_product_profile_option
  WHERE product_profile_id IN (SELECT id FROM k_prof) AND option_group_id IS NOT NULL;

-- -------------------------------------------------------------------------------------
-- 1. Proba: Druckdaten-Prüfung (Kinder zuerst; Kaskade über artwork würde es auch tun)
-- -------------------------------------------------------------------------------------
DELETE FROM ld_proba_acknowledgement;
DELETE FROM ld_proba_check_item;
DELETE FROM ld_proba_approval;
DELETE FROM ld_proba_log;
DELETE FROM ld_proba_message;
DELETE FROM ld_proba_handover;
DELETE FROM ld_proba_artwork_file;
DELETE FROM ld_proba_artwork;
DELETE FROM ld_proba_upload;                -- kein FK; Dateien unter files/ld-proba/upload separat entfernen
-- bleiben: ld_proba_check_profile, ld_proba_message_block(+_translation)

-- -------------------------------------------------------------------------------------
-- 2. Opus: interne Produktion
-- -------------------------------------------------------------------------------------
DELETE FROM ld_opus_log;
DELETE FROM ld_opus_job_file;
DELETE FROM ld_opus_job_step;
DELETE FROM ld_opus_gang_job;               -- kein FK
DELETE FROM ld_opus_gang;                   -- kein FK
DELETE FROM ld_opus_job;
DELETE FROM ld_opus_line_item_closed;       -- kein FK
DELETE FROM ld_opus_shipment_group;         -- kein FK
-- bleiben: ld_opus_station(+_user), ld_opus_process, ld_opus_routing_rule, ld_opus_setting_type, ld_opus_job_kind, ld_opus_change_log

-- -------------------------------------------------------------------------------------
-- 3. Ordo: Auftragsworkflow (Kaskaden hängen an ld_ordo_order; hier ausdrücklich, auch für Tabellen ohne FK)
-- -------------------------------------------------------------------------------------
DELETE FROM ld_ordo_complaint_media;
DELETE FROM ld_ordo_complaint_comment;
DELETE FROM ld_ordo_complaint_history;
DELETE FROM ld_ordo_complaint_position;
DELETE FROM ld_ordo_complaint_upload;       -- kein FK; Dateien unter files/ld-ordo/complaint-upload
DELETE FROM ld_ordo_complaint;
DELETE FROM ld_ordo_task;
DELETE FROM ld_ordo_event;
DELETE FROM ld_ordo_position;               -- vor Stufen-Löschung nötig (RESTRICT); Stufen selbst bleiben
DELETE FROM ld_ordo_supplier_reply;         -- kein FK
DELETE FROM ld_ordo_supplier_order;
DELETE FROM ld_ordo_charge;                 -- kein FK
DELETE FROM ld_ordo_inquiry;                -- kein FK
DELETE FROM ld_ordo_offer;                  -- kein FK
DELETE FROM ld_ordo_return;                 -- kein FK
DELETE FROM ld_ordo_archive_file;           -- kein FK; Dateien separat
DELETE FROM ld_ordo_order;
-- bleiben: ld_ordo_stage(+_translation,_trigger), ld_ordo_station, ld_ordo_workspace(+_role,_station), ld_ordo_role,
--          ld_ordo_text_template, ld_ordo_calendar_entry

-- -------------------------------------------------------------------------------------
-- 4. Pecunia: Mahnwesen, Gutschriften, Exporte
-- -------------------------------------------------------------------------------------
DELETE FROM ld_pecunia_export_item;
DELETE FROM ld_pecunia_export;
DELETE FROM ld_pecunia_op_import;
DELETE FROM ld_pecunia_settlement_position;
DELETE FROM ld_pecunia_settlement;
DELETE FROM ld_pecunia_dunning_notice;
DELETE FROM ld_pecunia_dunning;
-- Entschieden Umgebung 20.12.: löschen (sauberer Testbeginn)
DELETE FROM ld_pecunia_customer_block;
DELETE FROM ld_pecunia_prepayment;                -- Zahlungsaufforderungen Vorkasse (ZA-…), neu seit 22.12.
-- bleiben: ld_pecunia_dunning_level, ld_pecunia_payment_term, ld_pecunia_surcharge, ld_pecunia_holiday

-- -------------------------------------------------------------------------------------
-- 5. Vectura: Sendungen
-- -------------------------------------------------------------------------------------
DELETE FROM ld_vectura_shipping_cost;
DELETE FROM ld_vectura_damage_report;
DELETE FROM ld_vectura_return_receipt;
DELETE FROM ld_vectura_shipment;            -- Etiketten-Medien (label_media_id) stehen in medien-loeschen.txt
-- bleiben: Kalender, Dienstleister, Formatstaffel, Produktionsprofile, Quellen, Tarife, Zonen

-- -------------------------------------------------------------------------------------
-- 6. LieferLotse: Nachrichten der Lieferanten (Lieferanten selbst bleiben)
-- -------------------------------------------------------------------------------------
DELETE FROM ld_supplier_message;            -- Dateien unter files/lieferlotse/*/archive|error|inbox separat

-- -------------------------------------------------------------------------------------
-- 7. Partnerportal: Zuordnungen zu Bestellungen und Zwischenstände
-- -------------------------------------------------------------------------------------
DELETE FROM ld_partnerportal_commission_assignment;
DELETE FROM ld_partnerportal_checkout;
-- Entschieden Umgebung 20.12.: löschen (sauberer Testbeginn)
DELETE FROM ld_partnerportal_commission_log;
DELETE FROM ld_partnerportal_commission;

-- -------------------------------------------------------------------------------------
-- 8. Mensura: Daten je Bestellposition
-- -------------------------------------------------------------------------------------
DELETE FROM ld_mensura_order_line_item_logistics;
DELETE FROM ld_mensura_order_line_item;

-- -------------------------------------------------------------------------------------
-- 9. Mollie (Fremdplugin): Erstattungen, Abos, Zahlungs-Sitzungen
-- -------------------------------------------------------------------------------------
DELETE FROM mollie_refund_item;
DELETE FROM mollie_refund;
DELETE FROM mollie_session_payments;
DELETE FROM mollie_subscription_history;
DELETE FROM mollie_subscription_address;
DELETE FROM mollie_subscription;

-- -------------------------------------------------------------------------------------
-- 10. Shopware-Kern: Belege, Bestellungen, Warenkörbe, Protokolle
-- -------------------------------------------------------------------------------------
DELETE FROM cart;                           -- gespeicherte Warenkörbe
DELETE FROM document_file;                  -- Kaskade über document, hier zur Klarheit
DELETE FROM document;                       -- MUSS vor `order` (FK RESTRICT); Beleg-Dateien (media) folgen über die Medien-API
DELETE FROM `order`;                        -- Kaskade: order_address, order_customer, order_delivery(+_position), order_line_item, order_transaction, order_tag
DELETE FROM state_machine_history;          -- Statusverlauf (nur Bestellung, Zahlung, Lieferung, Ordo-Position)
DELETE FROM messenger_messages;             -- Warteschlange (derzeit leer); geplante Aufgaben reiht der Scheduler neu ein
DELETE FROM log_entry;                      -- Systemprotokoll (nach Dump!)
DELETE FROM version WHERE id <> 0x0FA91CE3E96A4BC2BE4BD9CE752C3425;   -- Bestellversionen (Kaskade: version_commit, version_commit_data); live-Version ausgenommen

-- -------------------------------------------------------------------------------------
-- 11. Stammdaten filtern: nur die drei Artikel bleiben
-- -------------------------------------------------------------------------------------
-- Profile und Zuordnungen der zu löschenden Artikel zuerst (product_profile_material verweist mit RESTRICT auf
-- Kalkulation/Material). Die Artikel selbst löscht Schritt B (Admin-API).
DELETE FROM ld_mensura_accessory_rule WHERE product_id IS NOT NULL AND product_id NOT IN (SELECT id FROM k_prod);
DELETE FROM ld_mensura_product_profile    WHERE product_id NOT IN (SELECT id FROM k_prod);   -- Kaskade: _material, _option, feature_value, use_case_assignment
DELETE FROM ld_supplier_product           WHERE product_id NOT IN (SELECT id FROM k_prod);

-- Kalkulationen: Kaskade auf calculation_material, calculation_option_value, customer_group_rule/_tier, logistics_rule, price_table(+_row)
DELETE FROM ld_mensura_calculation WHERE id NOT IN (SELECT id FROM k_calc);

-- Material-Zuordnungen und Materialien (Kaskade: calculation_material/_option_value, tier, feature_value, price_table, Übersetzung)
DELETE FROM ld_mensura_calculation_material WHERE material_id NOT IN (SELECT id FROM k_mat);
DELETE FROM ld_mensura_material WHERE id NOT IN (SELECT id FROM k_mat);

-- Optionswerte, -gruppen, -sets (Kaskade: Übersetzungen, set_group, profile_option, calculation_option_value)
DELETE FROM ld_mensura_option_value WHERE id NOT IN (SELECT id FROM k_ov);
DELETE FROM ld_mensura_option_group WHERE id NOT IN (SELECT id FROM k_grp);
DELETE FROM ld_mensura_option_set   WHERE id NOT IN (SELECT id FROM k_set);

-- Zeilen ohne FK oder mit NULL-Spalten (NULL-sicher): Staffelpreise und Merkmalswerte, die nichts Behaltenes meinen
DELETE FROM ld_mensura_customer_group_tier
  WHERE COALESCE(calculation_id IN (SELECT id FROM k_calc), 0) = 0
    AND COALESCE(material_id IN (SELECT id FROM k_mat), 0) = 0;
DELETE FROM ld_mensura_feature_value
  WHERE COALESCE(material_id IN (SELECT id FROM k_mat), 0) = 0
    AND COALESCE(option_value_id IN (SELECT id FROM k_ov), 0) = 0
    AND COALESCE(product_profile_id IN (SELECT id FROM k_prof), 0) = 0;

-- Lieferanten-Material-Zuordnung (material_id ohne FK, sonst verwaist; Lieferanten bleiben)
DELETE FROM ld_supplier_material
  WHERE COALESCE(material_id IN (SELECT id FROM k_mat), 0) = 0;

-- -------------------------------------------------------------------------------------
-- 12. Optional (auskommentiert; UPDATE bzw. Abmeldung, bewusst nicht Teil der „sicheren DELETEs“)
-- -------------------------------------------------------------------------------------
-- Abgeleitete Zähler der Kunden und Artikel zurücksetzen:
UPDATE customer SET order_count = 0, order_total_amount = 0, last_order_date = NULL;
UPDATE product SET sales = 0;
-- Storefront-Sitzungen/Warenkorb-Token verwerfen (meldet Shop-Kunden ab, Admin bleibt angemeldet):
DELETE FROM sales_channel_api_context;

-- -------------------------------------------------------------------------------------
-- 13. Prüfteil (liest nur): alles bis auf die behaltenen Zahlen sollte 0 sein
-- -------------------------------------------------------------------------------------
SELECT 'order' AS tabelle, COUNT(*) AS zeilen FROM `order`
UNION ALL SELECT 'document', COUNT(*) FROM document
UNION ALL SELECT 'ld_ordo_order', COUNT(*) FROM ld_ordo_order
UNION ALL SELECT 'ld_ordo_event', COUNT(*) FROM ld_ordo_event
UNION ALL SELECT 'ld_opus_job', COUNT(*) FROM ld_opus_job
UNION ALL SELECT 'ld_proba_artwork', COUNT(*) FROM ld_proba_artwork
UNION ALL SELECT 'ld_vectura_shipment', COUNT(*) FROM ld_vectura_shipment
UNION ALL SELECT 'ld_mensura_order_line_item', COUNT(*) FROM ld_mensura_order_line_item
UNION ALL SELECT 'ld_pecunia_dunning', COUNT(*) FROM ld_pecunia_dunning
UNION ALL SELECT 'log_entry', COUNT(*) FROM log_entry
UNION ALL SELECT 'ld_mensura_product_profile (soll 2)', COUNT(*) FROM ld_mensura_product_profile
UNION ALL SELECT 'ld_mensura_calculation (soll 2)', COUNT(*) FROM ld_mensura_calculation
UNION ALL SELECT 'ld_mensura_material (soll 13)', COUNT(*) FROM ld_mensura_material
UNION ALL SELECT 'ld_mensura_option_value (soll 51)', COUNT(*) FROM ld_mensura_option_value
UNION ALL SELECT 'ld_mensura_option_group', COUNT(*) FROM ld_mensura_option_group
UNION ALL SELECT 'ld_mensura_option_set (soll 2)', COUNT(*) FROM ld_mensura_option_set
UNION ALL SELECT 'ld_supplier_material', COUNT(*) FROM ld_supplier_material
UNION ALL SELECT 'ld_supplier_product (soll 1)', COUNT(*) FROM ld_supplier_product
UNION ALL SELECT 'ld_supplier (soll 3, unverändert)', COUNT(*) FROM ld_supplier
UNION ALL SELECT 'product (noch 50, nach Schritt B 3)', COUNT(*) FROM product
UNION ALL SELECT 'profile_option.value_ids gefüllt (soll 0)', COUNT(*) FROM ld_mensura_product_profile_option
  WHERE value_ids IS NOT NULL AND product_profile_id IN (SELECT id FROM k_prof);

-- Standard: Probelauf. Zum Scharfschalten ROLLBACK durch COMMIT ersetzen.
ROLLBACK;
-- COMMIT;

-- Nach Schritt B/C zusätzlich prüfen (SELECT):
--   SELECT COUNT(*) FROM seo_url WHERE route_name = 'frontend.detail.page';        -- soll 3 (Artikelseiten der drei Artikel)
--   SELECT COUNT(*) FROM media;                                                    -- Rest: Kategorie-, CMS-, Zahlart-, Themebilder
--   SELECT COUNT(*) FROM product_media;  SELECT COUNT(*) FROM product_visibility;  -- 3 Artikel

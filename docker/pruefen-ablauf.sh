#!/usr/bin/env bash
# Prüft den Ablauf einer oder mehrerer Bestellungen auf LD-DEV über die Datenbank und den MailCatcher
# und gibt je Bestellung eine Übersicht ✅/❌/– aus. Nur lesend, braucht keine Sperre, beliebig oft wiederholbar
# (Nachtest vor und während der Mitarbeiter-Testphase, Benutzer 08.12.).
#
# Aufruf (auf LD-DEV):
#   ~/projekte/sw6-entwicklung-lohndruckerei/docker/pruefen-ablauf.sh                  # Standard: 10006 10004
#   ~/projekte/sw6-entwicklung-lohndruckerei/docker/pruefen-ablauf.sh 10012 10013
#   PRUEF_KURZ=1 …/pruefen-ablauf.sh 10012                                            # nur die Zusammenfassung
#
# Bedeutung:  ✅ vorhanden und stimmig · ❌ fehlt oder widersprüchlich · – trifft für diese Bestellung nicht zu
# Exit-Code: 0 = kein ❌, 1 = mindestens ein ❌, 2 = Aufruf- oder Verbindungsfehler.
#
# Stand: Gerüst (Umgebung LD-DEV, 2026-12-08). Geprüft wird die Kette
#   Bestellung → Ordo-Akte → Positionen mit Stufe → Proba-Akte → Opus-Job → Sendung → Reklamation mit Verlauf
#   → Gutschrift (Pecunia) → Kundenmails im MailCatcher.
# Um den 14.12. kommen die Korrekturen aus dem Reklamationstest dazu (Erwartungen je Bestellung).
set -uo pipefail

container=${SW_CONTAINER:-shopware}
mailcatcher=${PRUEF_MAILCATCHER:-http://127.0.0.1:1080}
live=0fa91ce3e96a4bc2be4bd9ce752c3425   # Live-Version von order/order_line_item
(( $# )) || set -- 10006 10004

sql() { docker exec "$container" mysql -uroot -proot --default-character-set=utf8mb4 -N -B shopware -e "$1" 2>/dev/null; }
sqlp() { sql "$1" | tr '\t' '|'; }   # Felder mit | trennen, damit leere Felder erhalten bleiben
sql "SELECT 1" >/dev/null || { echo "Keine Verbindung zur Datenbank im Container $container." >&2; exit 2; }

fehler=0
zeile() {  # zeile <✅|❌|–> <Prüfung> <Angabe>
    [[ $1 == ❌ ]] && fehler=1
    [[ -n ${PRUEF_KURZ:-} && $1 != ❌ ]] && return
    printf "  %s %-22s %s\n" "$1" "$2" "$3"
}

mails=$(mktemp); trap 'rm -f "$mails"' EXIT
curl -s --max-time 10 "$mailcatcher/messages" -o "$mails" || : >"$mails"

for nr in "$@"; do
    [[ $nr =~ ^[0-9A-Za-z-]+$ ]] || { echo "Ungültige Bestellnummer: $nr" >&2; exit 2; }
    o=$(sqlp "SELECT HEX(o.id), o.order_date_time, IFNULL(l.code,'?'), IFNULL(oc.email,''), IFNULL(sm.technical_name,'')
             FROM \`order\` o
             LEFT JOIN language la ON la.id = o.language_id LEFT JOIN locale l ON l.id = la.locale_id
             LEFT JOIN order_customer oc ON oc.order_id = o.id AND oc.order_version_id = o.version_id
             LEFT JOIN state_machine_state sm ON sm.id = o.state_id
             WHERE o.order_number = '$nr' AND o.version_id = UNHEX('$live') LIMIT 1")
    echo "Bestellung $nr"
    if [[ -z $o ]]; then zeile ❌ "Bestellung" "nicht gefunden"; echo; continue; fi
    IFS='|' read -r oid datum sprache email status <<<"$o"
    zeile ✅ "Bestellung" "vom ${datum%% *}, Sprache $sprache, Status $status"
    [[ $sprache == de-DE ]] || zeile – "Sprache" "nicht de-DE: Kundenmails kommen nicht auf Deutsch"
    w="order_id = UNHEX('$oid')"

    # Ordo-Akte und Positionen
    akte=$(sql "SELECT HEX(id) FROM ld_ordo_order WHERE $w AND order_version_id = UNHEX('$live') LIMIT 1")
    if [[ -n $akte ]]; then
        zeile ✅ "Ordo-Akte" "vorhanden"
        read -r pos ohne <<<"$(sql "SELECT COUNT(*), SUM(stage_id IS NULL) FROM ld_ordo_position WHERE ordo_order_id = UNHEX('$akte')")"
        stufen=$(sql "SELECT GROUP_CONCAT(DISTINCT COALESCE(t.name, d.name, s.technical_name) SEPARATOR ', ')
                      FROM ld_ordo_position p JOIN ld_ordo_stage s ON s.id = p.stage_id
                      LEFT JOIN ld_ordo_stage_translation t ON t.ld_ordo_stage_id = s.id
                           AND t.language_id = (SELECT language_id FROM \`order\` WHERE id = UNHEX('$oid') AND version_id = UNHEX('$live'))
                      LEFT JOIN ld_ordo_stage_translation d ON d.ld_ordo_stage_id = s.id AND d.language_id = UNHEX('2fbb5fe2e29a4d70aa5854ce7ce3e20b')
                      WHERE p.ordo_order_id = UNHEX('$akte')" || true)
        if (( ${pos:-0} == 0 )); then zeile ❌ "Positionen" "keine Ordo-Positionen"
        elif (( ${ohne:-0} > 0 )); then zeile ❌ "Positionen" "$pos, davon $ohne ohne Stufe"
        else zeile ✅ "Positionen" "$pos, Stufe: ${stufen:-?}"; fi
    else
        zeile ❌ "Ordo-Akte" "fehlt"
    fi

    # Proba, Opus, Vectura
    read -r n st <<<"$(sql "SELECT COUNT(*), IFNULL(GROUP_CONCAT(DISTINCT status),'') FROM ld_proba_artwork WHERE $w AND order_version_id = UNHEX('$live')")"
    (( ${n:-0} )) && zeile ✅ "Proba-Akte" "$n ($st)" || zeile – "Proba-Akte" "keine (keine Druckdaten-Position?)"
    read -r n st <<<"$(sql "SELECT COUNT(*), IFNULL(GROUP_CONCAT(DISTINCT CONCAT(job_number,' ',status) SEPARATOR ', '),'') FROM ld_opus_job WHERE $w")"
    (( ${n:-0} )) && zeile ✅ "Opus-Job" "$st" || zeile – "Opus-Job" "keiner (keine interne Position?)"
    read -r n st <<<"$(sql "SELECT COUNT(*), IFNULL(GROUP_CONCAT(DISTINCT status),'') FROM ld_vectura_shipment WHERE $w")"
    (( ${n:-0} )) && zeile ✅ "Sendung" "$n ($st)" || zeile – "Sendung" "keine (entsteht erst bei „Versand fertig“)"

    # Reklamationen mit Verlauf
    while IFS='|' read -r kid knr kst kres; do
        [[ -z $kid ]] && continue
        h=$(sql "SELECT COUNT(*) FROM ld_ordo_complaint_history WHERE complaint_id = UNHEX('$kid')")
        if (( ${h:-0} == 0 )); then zeile ❌ "Reklamation $knr" "$kst, aber kein Verlauf"
        else zeile ✅ "Reklamation $knr" "$kst${kres:+ ($kres)}, $h Verlaufseinträge"; fi
    done <<<"$(sqlp "SELECT HEX(id), number, state, IFNULL(resolution,'') FROM ld_ordo_complaint WHERE $w")"
    [[ -z $(sql "SELECT 1 FROM ld_ordo_complaint WHERE $w LIMIT 1") ]] && zeile – "Reklamation" "keine"

    # Gutschriften und Erstattungen (Pecunia)
    rechnung=$(sql "SELECT COUNT(*) FROM document d JOIN document_type dt ON dt.id = d.document_type_id WHERE d.$w AND dt.technical_name = 'invoice'")
    while IFS='|' read -r typ dok rst; do
        [[ -z $typ ]] && continue
        if [[ -z $dok ]] && (( ${rechnung:-0} )); then zeile ❌ "Beleg ($typ)" "ohne Belegnummer, obwohl eine Rechnung da ist${rst:+; Erstattung $rst}"
        elif [[ -z $dok ]]; then zeile – "Beleg ($typ)" "ohne Belegnummer (keine Rechnung zur Bestellung)${rst:+; Erstattung $rst}"
        else zeile ✅ "Beleg ($typ)" "$dok${rst:+, Erstattung $rst}"; fi
    done <<<"$(sqlp "SELECT type, IFNULL(document_number,''), IFNULL(refund_state,'') FROM ld_pecunia_settlement WHERE $w")"
    [[ -z $(sql "SELECT 1 FROM ld_pecunia_settlement WHERE $w LIMIT 1") ]] && zeile – "Gutschrift" "keine"

    # Kundenmails im MailCatcher (an die Adresse der Bestellung, Betreff oder Empfänger passend)
    if [[ ! -s $mails ]]; then zeile ❌ "Kundenmails" "MailCatcher nicht erreichbar ($mailcatcher)"
    elif [[ -n $email ]]; then
        anz=$(python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); e=sys.argv[2].lower(); print(sum(1 for x in m if any(e in r.lower() for r in x.get("recipients",[]))))' "$mails" "$email" 2>/dev/null || echo 0)
        (( anz )) && zeile ✅ "Kundenmails" "$anz an $email" || zeile ❌ "Kundenmails" "keine an $email"
    fi
    echo
done

if (( fehler )); then echo "Ergebnis: ❌ mindestens eine Prüfung fehlgeschlagen"; exit 1; fi
echo "Ergebnis: ✅ alles stimmig"

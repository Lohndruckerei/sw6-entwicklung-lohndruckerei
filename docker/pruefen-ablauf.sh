#!/usr/bin/env bash
# Prüft den Ablauf einer oder mehrerer Bestellungen auf LD-DEV über die Datenbank und den MailCatcher
# und gibt je Bestellung eine Übersicht ✅/❌/– aus. Nur lesend, braucht keine Sperre, beliebig oft wiederholbar
# (Nachtest vor und während der Mitarbeiter-Testphase, Benutzer 08.12.).
#
# Aufruf (auf LD-DEV):
#   ~/projekte/sw6-entwicklung-lohndruckerei/docker/pruefen-ablauf.sh                  # Standard: 10006 10004
#   ~/projekte/sw6-entwicklung-lohndruckerei/docker/pruefen-ablauf.sh 10012 10013      # Rolle wird aus dem Kommentar erkannt
#   ~/projekte/sw6-entwicklung-lohndruckerei/docker/pruefen-ablauf.sh A=10050 B=10051  # Rolle (A–E, P) ausdrücklich angeben
#   ~/projekte/sw6-entwicklung-lohndruckerei/docker/pruefen-ablauf.sh --testphase      # alle Bestellungen mit Kommentar UMGEBUNG-TESTPHASE-%
#   ~/projekte/sw6-entwicklung-lohndruckerei/docker/pruefen-ablauf.sh --probe          # Probedurchlauf: Kommentar UMGEBUNG-PROBE-%
#   PRUEF_KURZ=1 …/pruefen-ablauf.sh 10012                                            # nur die Zusammenfassung
#
# Bedeutung:  ✅ vorhanden und stimmig · ❌ fehlt oder widerspricht sich · – noch nicht erreicht / trifft nicht zu
# Die Tester arbeiten die Abläufe Schritt für Schritt ab: Was noch nicht passiert ist, gibt „–“. ❌ gibt es nur bei
# Widersprüchen (z. B. Sendung shipped, aber Opus-Gruppe nicht done; Meldung mit Status error; EK im Payload;
# echter Transport aktiv).
# Exit-Code: 0 = kein ❌, 1 = mindestens ein ❌, 2 = Aufruf- oder Verbindungsfehler.
#
# Rollen der Testbestellungen (Testplan „Testdaten für alle Abläufe“, Kommentar UMGEBUNG-TESTPHASE-<Buchstabe>):
#   A Comdatek-Position mit Druckdatei · B intern mit Versand · C wie B mit Rechnung · D intern Menge 3, Teilsendung
#   E intern Menge 1, Abholung · P Partnerportal-Bestellung
# Ohne Rolle laufen nur die allgemeinen Prüfungen (Kette Bestellung → … → Kundenmails).
#
# Stand: 2026-12-09, Prüfpunkte aus dem Testplan eingebaut (Blöcke je Plugin: Mensura, Ordo, Opus, Vectura,
#   LieferLotse, Partnerportal; Schutzprüfung der Lieferanten-Schnittstellen einmal je Lauf).
#   Abweichungen Testplan ↔ echte DB (die DB gilt):
#   - Mensura: order_line_item.total_price ist bei Bruttopreisen brutto; verglichen wird der Nettowert (abzüglich Steuer).
#   - Opus: ld_opus_shipment_group.quantities ist {orderLineItemId: Menge} (nicht jobId); ld_opus_log hat action/reason
#     (kein payload/message), actor_type ist integration|user|system.
#   - Ordo: Statusnamen der Position sind new, awaiting_artwork, artwork_check, awaiting_payment, released,
#     in_production, shipped; Ziel heißt `internal`/`supplier`; „Freigabe C“ steht als payment_cleared im Protokoll
#     bzw. in ld_ordo_order.payment_release (Ereignis payment_released gibt es nicht).
#   - Lieferantenbestellung: nach der Bestätigung steht status = confirmed (nicht mehr sent); beides gilt als stimmig.
#   - Vectura: Sendungsstatus sind shipped/cancelled; Ersatzsendungen tragen complaint_id/complaint_number.
#   - Probedurchlauf 09.12. (260113–260118): D zählt nur Opus-Sendungen (origin internal), von Hand angelegte stehen
#     getrennt; die Zeile duplicate (LieferLotse Schritt 7) hat keine order_number und wird über file_hash zugeordnet;
#     P läuft wie B durch Opus und Vectura; eine aktuelle Proba-Übergabe mit Status failed ist ❌.
set -uo pipefail

container=${SW_CONTAINER:-shopware}
mailcatcher=${PRUEF_MAILCATCHER:-http://127.0.0.1:1080}
live=0fa91ce3e96a4bc2be4bd9ce752c3425   # Live-Version von order/order_line_item
lldir=/var/www/html/files/lieferlotse/COMDATEK

sql() { docker exec "$container" mysql -uroot -proot --default-character-set=utf8mb4 -N -B shopware -e "$1" 2>/dev/null; }
# ld_supplier.id von COMDATEK über die Lieferantennummer (die ID ändert sich bei jeder Neuinstallation, Neuaufbau 15.12.)
comdatek=$(sql "SELECT HEX(id) FROM ld_supplier WHERE supplier_number = 'COMDATEK' LIMIT 1")
sqlp() { sql "$1" | tr '\t' '|'; }   # Felder mit | trennen, damit leere Felder erhalten bleiben
sqln() { sql "$1" | sed -E "s/(^|\t)NULL(\t|$)/\10\2/g; s/(^|\t)NULL(\t|$)/\10\2/g"; }   # NULL aus SUM() in 0 wandeln (für Zahlenfelder)
sql "SELECT 1" >/dev/null || { echo "Keine Verbindung zur Datenbank im Container $container." >&2; exit 2; }

fehler=0
zeile() {  # zeile <✅|❌|–> <Prüfung> <Angabe>
    [[ $1 == ❌ ]] && fehler=1
    [[ -n ${PRUEF_KURZ:-} && $1 != ❌ ]] && return
    printf "  %s %-30s %s\n" "$1" "$2" "$3"
}

# ---- Aufruf auswerten: Liste "ROLLE|NUMMER" -------------------------------------------------------------------
testphase=0
muster=UMGEBUNG-TESTPHASE
auftraege=()
for a in "$@"; do
    case $a in
        --testphase) testphase=1 ;;
        --probe) testphase=1; muster=UMGEBUNG-PROBE ;;
        -h|--help) sed -n '2,20p' "$0"; exit 0 ;;
        [A-Ea-eP]=*) r=${a%%=*}; auftraege+=("${r^^}|${a#*=}") ;;
        -*) echo "Unbekannte Option: $a" >&2; exit 2 ;;
        *) auftraege+=("|$a") ;;
    esac
done
if (( testphase )); then
    while IFS='|' read -r nr kom; do
        [[ -n $nr ]] && auftraege+=("${kom: -1}|$nr")
    done <<<"$(sqlp "SELECT order_number, TRIM(customer_comment) FROM \`order\` WHERE version_id = UNHEX('$live')
                     AND customer_comment LIKE '$muster-%' ORDER BY order_date_time, order_number")"
fi
(( ${#auftraege[@]} || testphase )) || auftraege=("|10006" "|10004")

# ---- Kundenmails: einmal laden, auf Empfänger und Betreff verdichten (der MailCatcher sammelt auch Cron-Mails) ---
mails=$(mktemp); mt=$(mktemp); trap 'rm -f "$mails" "$mt"' EXIT
curl -s --max-time 20 "$mailcatcher/messages" -o "$mails" || : >"$mails"
if [[ -s $mails ]]; then
    python3 -c '
import json, sys
m = json.load(open(sys.argv[1]))
with open(sys.argv[2], "w") as f:
    for x in m:
        r = ";".join(x.get("recipients", []))
        if "postmaster@" in r: continue
        f.write(r.lower() + "\t" + x.get("subject", "").replace("\t", " ").replace("\n", " ") + "\n")
' "$mails" "$mt" 2>/dev/null || : >"$mt"
else
    : >"$mt"
fi
mailok=0; [[ -s $mails ]] && mailok=1

mailanz() {  # mailanz <awk-Regex auf den Betreff> – Anzahl passender Mails (nicht an postmaster)
    awk -F'\t' -v re="$1" '$2 ~ re {n++} END {print n+0}' "$mt"
}

# ---- Schutzprüfung LieferLotse (einmal je Lauf) ---------------------------------------------------------------
schutz_geprueft=0
bl_schutz() {
    (( schutz_geprueft )) && return; schutz_geprueft=1
    local n tr rec zw
    echo "Schutz vor echter Bestellung (COMDATEK, alle aktiven Schnittstellen, einmal je Lauf)"
    n=0
    while IFS='|' read -r zw tr rec; do
        [[ -z $tr ]] && continue
        n=$((n + 1))
        case $tr in
            portal_manual) zeile ✅ "LieferLotse: $zw" "$tr" ;;
            email)
                if [[ $rec == *.test || $rec == *.local ]]; then zeile ✅ "LieferLotse: $zw" "email an $rec"
                else zeile ❌ "LieferLotse: $zw" "email an $rec (echte Adresse, erwartet .test/.local)"; fi ;;
            ftp|sftp|rest_api|soap|webhook) zeile ❌ "LieferLotse: $zw" "$tr ist aktiv (echter Weg, solange Testphase läuft verboten)" ;;
            *) zeile ❌ "LieferLotse: $zw" "unbekannter aktiver Transport „$tr“" ;;
        esac
    # alle Zwecke (order_out, artwork_out, …), LieferLotse 09.12.: erlaubt nur portal_manual oder email an .test/.local
    done <<<"$(sqlp "SELECT i.purpose, i.transport, IFNULL(i.config->>'\$.recipient','') FROM ld_supplier_interface i
                     JOIN ld_supplier s ON s.id = i.supplier_id
                     WHERE s.supplier_number = 'COMDATEK' AND i.active = 1 ORDER BY i.purpose, i.name")"
    (( n )) || zeile – "LieferLotse: Transport" "keine aktive Schnittstelle für COMDATEK"
    echo
}

# ---- Block Mensura --------------------------------------------------------------------------------------------
bl_mensura() {
    local ges=0 lid fehlt vm sale netto calp cals sup deliv ek
    declare -A gesehen=()
    local rows
    rows=$(sqlp "SELECT HEX(li.id), m.id IS NULL, IFNULL(m.order_line_item_version_id = li.version_id, 0),
                    ROUND(li.total_price - IF(o.price->>'\$.taxStatus' = 'gross',
                        IFNULL((SELECT SUM(t.tax) FROM JSON_TABLE(li.price, '\$.calculatedTaxes[*]' COLUMNS(tax DOUBLE PATH '\$.tax')) t), 0), 0), 2),
                    IFNULL(m.sale_total, ''), IFNULL(li.payload->>'\$.ldMensura.calculation', ''), IFNULL(m.calculation_technical_name, ''),
                    IFNULL(HEX(m.supplier_id), ''), IFNULL(li.payload->>'\$.ldMensura.delivery', ''),
                    CAST(li.payload->'\$.ldMensura' AS CHAR) REGEXP '\"[A-Za-z_]*(purchase|margin)[A-Za-z_]*\"[ ]*:'
                 FROM order_line_item li JOIN \`order\` o ON o.id = li.order_id AND o.version_id = li.version_id
                 LEFT JOIN ld_mensura_order_line_item m ON m.order_line_item_id = li.id 
                 WHERE li.order_id = UNHEX('$oid') AND li.version_id = UNHEX('$live') AND li.payload->'\$.ldMensura' IS NOT NULL")
    local vabw=0 dup=0 abw=0 oh=0 supok=0 supfalsch="" ekn=0 delivs="" cn=0 supintern=0
    # Seit 09.12. (ab ca. 20:30) trägt der Schnappschuss bei interner Produktion den LieferLotse-Lieferanten INTERN
    # (ld_supplier.internal = 1) statt leer; beides gilt als intern (Probedurchlauf 2, 260142/260143).
    local internid; internid=$(sql "SELECT IFNULL(GROUP_CONCAT(HEX(id)), '') FROM ld_supplier WHERE internal = 1")
    while IFS='|' read -r lid fehlt vm netto sale calp cals sup deliv ek; do
        [[ -z $lid ]] && continue
        ges=$((ges + 1))
        if [[ $fehlt == 1 ]]; then oh=$((oh + 1)); continue; fi
        [[ $vm == 1 ]] && { [[ -n ${gesehen[$lid]:-} ]] && dup=$((dup + 1)); gesehen[$lid]=1; } || vabw=$((vabw + 1))
        awk -v a="$netto" -v b="$sale" 'BEGIN{d=a-b; if(d<0)d=-d; exit !(d>0.02)}' && abw=$((abw + 1))
        [[ $calp != "$cals" ]] && cn=$((cn + 1))
        [[ $ek == 1 ]] && ekn=$((ekn + 1))
        [[ -n $deliv && $delivs != *"$deliv"* ]] && delivs+="${delivs:+, }$deliv"
        if [[ ${sup^^} == "$comdatek" ]]; then supok=$((supok + 1))
        elif [[ -n $sup && ${internid:-} == *"${sup^^}"* ]]; then supintern=$((supintern + 1))
        elif [[ -n $sup ]]; then supfalsch=$sup; fi
    done <<<"$rows"
    if (( ! ges )); then zeile – "Mensura: Schnappschuss" "keine Mensura-Position in der Bestellung"; return; fi
    if (( oh )); then zeile ❌ "Mensura: Schnappschuss" "$oh von $ges Positionen ohne Schnappschuss"
    elif (( dup )); then zeile ❌ "Mensura: Schnappschuss" "mehrfach vorhanden ($dup Duplikate)"
    elif (( abw )); then zeile ❌ "Mensura: Schnappschuss" "sale_total weicht bei $abw Position(en) vom Nettopreis ab"
    elif (( cn )); then zeile ❌ "Mensura: Schnappschuss" "Kalkulation im Schnappschuss ≠ payload.ldMensura.calculation ($cn)"
    else zeile ✅ "Mensura: Schnappschuss" "$ges Position(en), sale_total = netto, Kalkulation stimmt"
        (( vabw )) && zeile ❌ "Mensura: Version" "Schnappschuss hängt bei $vabw Position(en) nicht an der Live-Version (seit Mensura cb09db5 ein Fehler)"
    fi
    # Lieferant und Lieferzeit
    if [[ $rolle == A ]]; then
        if (( supok )); then zeile ✅ "Mensura: Lieferant" "COMDATEK, Lieferzeit ${delivs:-?}"
        else zeile ❌ "Mensura: Lieferant" "Bestellung A: kein Snapshot mit Lieferant COMDATEK${supfalsch:+ (stattdessen $supfalsch)}"; fi
    elif [[ $rolle =~ ^[B-EP]$ ]]; then
        if (( supok )) || [[ -n $supfalsch ]]; then zeile ❌ "Mensura: Lieferant" "intern erwartet, aber Lieferant im Snapshot"
        elif (( supintern )); then zeile ✅ "Mensura: Lieferant" "INTERN (intern), Lieferzeit ${delivs:-?}"
        else zeile ✅ "Mensura: Lieferant" "leer (intern), Lieferzeit ${delivs:-?}"; fi
    else
        zeile – "Mensura: Lieferant" "${supok} COMDATEK, Lieferzeit ${delivs:-?}"
    fi
    # EK bleibt intern
    if (( ekn )); then zeile ❌ "Mensura: EK im Payload" "purchase/margin steht in payload.ldMensura ($ekn Position(en))"
    else zeile ✅ "Mensura: EK im Payload" "keiner (purchase_total nur im Schnappschuss)"; fi
}

# ---- Block Ordo (rollenabhängig; die allgemeinen Prüfungen stehen oben in der Schleife) -----------------------
bl_ordo() {
    [[ -n $akte ]] || return
    local n bp op dupl s c
    declare -A zust=() ev=()
    n=$(sql "SELECT COUNT(*) FROM ld_ordo_order WHERE $w AND order_version_id = UNHEX('$live')")
    (( ${n:-0} > 1 )) && zeile ❌ "Ordo: Akte" "$n Akten zur Bestellung (erwartet 1)"
    read -r bp op dupl <<<"$(sqln "SELECT
        (SELECT COUNT(*) FROM order_line_item WHERE order_id = UNHEX('$oid') AND version_id = UNHEX('$live') AND type = 'product'),
        (SELECT COUNT(*) FROM ld_ordo_position WHERE ordo_order_id = UNHEX('$akte')),
        (SELECT COUNT(*) - COUNT(DISTINCT order_line_item_id) FROM ld_ordo_position WHERE ordo_order_id = UNHEX('$akte'))")"
    if (( ${dupl:-0} > 0 )); then zeile ❌ "Ordo: Positionen" "$dupl Bestellposition(en) mit mehreren Ordo-Positionen"
    elif (( ${op:-0} < ${bp:-0} )); then zeile ❌ "Ordo: Positionen" "nur $op Ordo-Positionen zu $bp Bestellpositionen"
    else zeile ✅ "Ordo: Positionen" "$op zu $bp Bestellpositionen, je genau eine"; fi

    # Status je Position und Versand
    local txt=""
    while IFS='|' read -r s c; do
        [[ -z $s ]] && continue; zust[$s]=$c; txt+="${txt:+, }$s ×$c"
    done <<<"$(sqlp "SELECT sm.technical_name, COUNT(*) FROM ld_ordo_position p JOIN state_machine_state sm ON sm.id = p.state_id
                     WHERE p.ordo_order_id = UNHEX('$akte') GROUP BY 1")"
    local alle=${zust[shipped]:-0}
    if (( alle > 0 && alle == ${op:-0} )); then zeile ✅ "Ordo: Status" "alle $alle Positionen shipped"
    elif (( ${sh_n:-0} > 0 && ${sh_menge:-0} >= ${best_menge:-1} && ${zust[awaiting_payment]:-0} > 0 )); then
        # Ordo 09.12.: bei offener Vorkasse bleibt die Position bewusst auf „Warten auf Zahlung“, auch nach dem Versand
        zeile – "Ordo: Status" "versendet, aber Vorkasse offen – Position bleibt bewusst auf awaiting_payment ($txt)"
    elif (( ${sh_n:-0} > 0 && ${sh_menge:-0} >= ${best_menge:-1} )); then
        zeile ❌ "Ordo: Status" "Bestellung vollständig versendet (Vectura), aber nicht alle Positionen shipped ($txt)"
    else
        zeile – "Ordo: Status" "noch nicht versendet (${txt:-keine})${zust[awaiting_payment]:+ – wartet auf Zahlung}"
    fi

    # Lieferantenbestellung
    local sn so st tr sp
    read -r sn <<<"$(sqln "SELECT COUNT(*) FROM ld_ordo_supplier_order WHERE ordo_order_id = UNHEX('$akte')")"
    if [[ $rolle == A ]]; then
        if (( ${sn:-0} == 0 )); then
            read -r sp <<<"$(sqln "SELECT COUNT(*) FROM ld_ordo_position WHERE ordo_order_id = UNHEX('$akte') AND target = 'supplier'")"
            if (( ${sp:-0} == 0 )); then zeile ❌ "Ordo: Lieferantenbestellung" "Bestellung A, aber keine Position mit Ziel Lieferant (Kunde @example.*? Testregel geht an INTERN)"
            else zeile – "Ordo: Lieferantenbestellung" "noch nicht gesendet"; fi
        else
            while IFS='|' read -r st tr; do
                case $st in
                    failed|error) zeile ❌ "Ordo: Lieferantenbestellung" "Status $st ($tr)" ;;
                    sent|confirmed|shipped|completed)
                        case $tr in
                            ftp|sftp|rest_api|soap|webhook) zeile ❌ "Ordo: Lieferantenbestellung" "$st über echten Transport $tr" ;;
                            *) zeile ✅ "Ordo: Lieferantenbestellung" "$st, Transport $tr" ;;
                        esac ;;
                    *) zeile – "Ordo: Lieferantenbestellung" "Status $st (noch nicht gesendet)" ;;
                esac
            done <<<"$(sqlp "SELECT status, IFNULL(transport,'') FROM ld_ordo_supplier_order WHERE ordo_order_id = UNHEX('$akte')")"
            read -r sp so <<<"$(sqln "SELECT SUM(supplier_order_id IS NOT NULL AND target = 'internal'), SUM(supplier_order_id IS NULL AND target = 'supplier')
                                      FROM ld_ordo_position WHERE ordo_order_id = UNHEX('$akte')")"
            if (( ${sp:-0} > 0 )); then zeile ❌ "Ordo: Position → Bestellung" "$sp Position(en) mit Ziel intern hängen an einer Lieferantenbestellung"
            elif (( ${so:-0} > 0 )); then zeile – "Ordo: Position → Bestellung" "$so Lieferantenposition(en) noch ohne supplier_order_id"
            else zeile ✅ "Ordo: Position → Bestellung" "supplier_order_id gesetzt, Ziel nicht intern"; fi
        fi
    elif [[ $rolle =~ ^[B-E]$ ]]; then
        (( ${sn:-0} > 0 )) && zeile ❌ "Ordo: Lieferantenbestellung" "interne Bestellung $rolle, aber $sn Lieferantenbestellung(en)"
    fi

    # Protokoll
    while IFS='|' read -r s c; do [[ -n $s ]] && ev[$s]=$c; done <<<"$(sqlp "SELECT type, COUNT(*) FROM ld_ordo_event WHERE ordo_order_id = UNHEX('$akte') GROUP BY 1")"
    local fehlend=""
    (( ${ev[created]:-0} )) || { zeile ❌ "Ordo: Protokoll" "Ereignis created fehlt"; }
    for s in assigned state_changed; do (( ${ev[$s]:-0} )) || fehlend+="${fehlend:+, }$s"; done
    if [[ -n $fehlend ]]; then zeile – "Ordo: Protokoll" "noch nicht erreicht: $fehlend (vorhanden: $(for k in "${!ev[@]}"; do printf '%s×%s ' "$k" "${ev[$k]}"; done))"
    else zeile ✅ "Ordo: Protokoll" "created, assigned, state_changed vorhanden"; fi
    # Zahlung
    local zk
    case $rolle in
        A|B)
            if (( ${ev[payment_marked_paid]:-0} )); then
                n=$(sql "SELECT COUNT(*) FROM ld_ordo_event WHERE ordo_order_id = UNHEX('$akte') AND type = 'payment_marked_paid' AND IFNULL(payload->>'\$.reason','') = ''")
                (( ${n:-0} )) && zeile ❌ "Ordo: Zahlung" "payment_marked_paid ohne payload.reason" || zeile ✅ "Ordo: Zahlung" "als bezahlt markiert, Grund steht im Protokoll"
            else zeile – "Ordo: Zahlung" "noch nicht als bezahlt markiert"; fi ;;
        C)
            zk=$(sql "SELECT COUNT(*) FROM ld_ordo_order WHERE id = UNHEX('$akte') AND payment_release IS NOT NULL")
            if (( ${ev[payment_released]:-0} + ${ev[payment_cleared]:-0} + ${zk:-0} )); then
                n=$(sql "SELECT COUNT(*) FROM ld_ordo_event WHERE ordo_order_id = UNHEX('$akte') AND type IN ('payment_released','payment_cleared') AND IFNULL(payload->>'\$.reason','') = ''")
                (( ${n:-0} )) && zeile ❌ "Ordo: Zahlung" "Freigabe ohne payload.reason" || zeile ✅ "Ordo: Zahlung" "freigegeben (Rechnung), Grund im Protokoll"
            else zeile – "Ordo: Zahlung" "noch nicht freigegeben"; fi ;;
    esac
    if (( ${ev[state_changed]:-0} )); then
        n=$(sqln "SELECT SUM(payload->>'\$.from' IS NULL OR payload->>'\$.to' IS NULL),
                        SUM(user_id IS NOT NULL AND IFNULL(user_name,'') = ''),
                        SUM(user_id IS NULL AND IFNULL(message,'') = '')
                 FROM ld_ordo_event WHERE ordo_order_id = UNHEX('$akte') AND type = 'state_changed'")
        read -r s c so <<<"$n"
        if (( ${s:-0} )); then zeile ❌ "Ordo: Statuswechsel" "$s ohne payload.from/to"
        elif (( ${c:-0} )); then zeile ❌ "Ordo: Statuswechsel" "$c von Hand ohne user_name"
        elif (( ${so:-0} )); then zeile ❌ "Ordo: Statuswechsel" "$so automatisch ohne Auslöser in message"
        else zeile ✅ "Ordo: Statuswechsel" "${ev[state_changed]} mit from/to, Benutzer bzw. Auslöser"; fi
    fi
}

# ---- Block Opus (B–E: interne Produktion) ---------------------------------------------------------------------
bl_opus() {
    local intern jobs dupl s c id nr2 st fin stn
    intern=$(sql "SELECT COUNT(*) FROM ld_ordo_position WHERE ordo_order_id = UNHEX('${akte:-00}') AND target = 'internal'")
    read -r jobs dupl <<<"$(sqln "SELECT COUNT(*), COUNT(*) - COUNT(DISTINCT order_line_item_id) FROM ld_opus_job WHERE order_id = UNHEX('$oid') AND kind IS NULL")"
    if (( ${jobs:-0} == 0 )); then zeile – "Opus: Job" "noch keiner (entsteht nach der Proba-Freigabe; ${intern:-0} interne Position(en))"; return; fi
    (( ${dupl:-0} )) && zeile ❌ "Opus: Job" "mehrere Jobs je Position ($dupl zu viel)"
    (( ${jobs:-0} < ${intern:-0} )) && zeile – "Opus: Job" "$jobs von ${intern:-0} internen Positionen haben einen Job"
    local fin_alle=0 jobs_done=0
    while IFS='|' read -r id nr2 st fin; do
        [[ -z $id ]] && continue
        read -r s c stn <<<"$(sqln "SELECT SUM(status IN ('done','skipped')), COUNT(*), SUM(status IN ('waiting','in_progress','blocked')) FROM ld_opus_job_step WHERE job_id = UNHEX('$id')")"
        local art
        art=$(sql "SELECT COUNT(*) FROM ld_opus_job_file WHERE job_id = UNHEX('$id') AND kind = 'artwork' AND superseded_at IS NULL")
        if [[ $st == done ]]; then
            jobs_done=$((jobs_done + 1))
            if [[ -z $fin ]]; then zeile ❌ "Opus: Job $nr2" "done ohne finished_at"
            elif (( ${stn:-0} )); then zeile ❌ "Opus: Job $nr2" "done, aber $stn Schritt(e) nicht erledigt"
            elif (( ${art:-0} == 0 )); then zeile ❌ "Opus: Dateien $nr2" "Job done, aber keine aktuelle Druckdatei (artwork)"
            else zeile ✅ "Opus: Job $nr2" "done, $c Schritte erledigt, $art Druckdatei(en)"; fi
        else
            zeile – "Opus: Job $nr2" "$st, ${s:-0} von ${c:-0} Schritten erledigt"
            (( ${art:-0} )) || zeile – "Opus: Dateien $nr2" "noch keine aktuelle Druckdatei (artwork)"
        fi
    done <<<"$(sqlp "SELECT HEX(id), job_number, status, IFNULL(finished_at,'') FROM ld_opus_job WHERE order_id = UNHEX('$oid') AND kind IS NULL ORDER BY job_number")"

    # Sendungsgruppen und Gegenprobe zu Vectura
    local gn=0 gdone=0 gtxt="" gid gst gor gfin gby gv gfrom gpick gq vst bad=0 gmenge=0
    while IFS='|' read -r gid gst gor gfin gby gv gfrom gpick gq vst; do
        [[ -z $gid ]] && continue
        gn=$((gn + 1)); gtxt+="${gtxt:+, }$gor/$gst/Menge $gq"
        if [[ $gst == done ]]; then
            gdone=$((gdone + 1)); gmenge=$((gmenge + ${gq:-0}))
            if [[ -z $gfin || -z $gby ]]; then zeile ❌ "Opus: Sendungsgruppe" "done ohne finished_at/finished_by_type"; bad=1
            elif [[ $gpick == 1 ]]; then :
            elif [[ -z $gv ]]; then zeile ❌ "Opus: Sendungsgruppe" "done, aber vectura_shipment_id leer"; bad=1
            elif [[ -z $vst ]]; then zeile ❌ "Opus: Sendungsgruppe" "done, aber die Vectura-Sendung existiert nicht"; bad=1
            elif [[ $vst != shipped ]]; then zeile ❌ "Opus: Sendungsgruppe" "done, aber Vectura-Sendung hat Status $vst"; bad=1; fi
        elif [[ -n $gv ]]; then
            zeile ❌ "Opus: Sendungsgruppe" "Vectura-Sendung ($vst) vorhanden, aber Gruppe nicht done (Status $gst)"; bad=1
        fi
    done <<<"$(sqlp "SELECT HEX(g.id), g.status, g.origin, IFNULL(g.finished_at,''), IFNULL(g.finished_by_type,''), IFNULL(HEX(g.vectura_shipment_id),''),
                            IFNULL(HEX(g.from_group_id),''), g.pickup,
                            (SELECT IFNULL(SUM(j.v),0) FROM JSON_TABLE(JSON_EXTRACT(g.quantities, '\$.*'), '\$[*]' COLUMNS(v INT PATH '\$')) j),
                            IFNULL(s.status,'')
                     FROM ld_opus_shipment_group g LEFT JOIN ld_vectura_shipment s ON s.id = g.vectura_shipment_id
                     WHERE g.order_id = UNHEX('$oid') ORDER BY g.created_at")"
    if (( ! gn )); then zeile – "Opus: Sendungsgruppe" "noch keine"
    elif (( ! bad )); then
        if (( gdone == gn )); then zeile ✅ "Opus: Sendungsgruppe" "$gn done ($gtxt)"; else zeile – "Opus: Sendungsgruppe" "$gdone von $gn done ($gtxt)"; fi
    fi
    # Vectura-Sendung shipped (Herkunft internal), aber keine Gruppe done
    n=$(sql "SELECT COUNT(*) FROM ld_vectura_shipment s WHERE s.order_id = UNHEX('$oid') AND s.origin = 'internal' AND s.status = 'shipped' AND s.cancelled_at IS NULL
             AND NOT EXISTS (SELECT 1 FROM ld_opus_shipment_group g WHERE g.vectura_shipment_id = s.id AND g.status = 'done')")
    (( ${n:-0} )) && zeile ❌ "Opus ↔ Vectura" "$n Sendung(en) shipped, aber keine zugehörige Opus-Gruppe done"
    if [[ $rolle == D ]]; then
        if (( gn < 2 )); then zeile – "Opus: Teilsendung" "noch keine zweite Gruppe"
        else
            n=$(sql "SELECT COUNT(*) FROM ld_opus_shipment_group g WHERE g.order_id = UNHEX('$oid') AND g.origin = 'partial'
                     AND g.from_group_id IN (SELECT id FROM ld_opus_shipment_group WHERE order_id = UNHEX('$oid'))")
            if (( ${n:-0} == 1 )); then
                if (( gdone == gn && gmenge != 3 )); then zeile ❌ "Opus: Teilsendung" "Mengen der Gruppen ergeben $gmenge statt 3"
                else zeile ✅ "Opus: Teilsendung" "Gruppe origin=partial mit from_group_id, Mengen $gmenge"; fi
            else zeile ❌ "Opus: Teilsendung" "$gn Gruppen, aber $n mit origin=partial und gültigem from_group_id (erwartet 1)"; fi
        fi
    fi

    # Protokoll
    declare -A lg=()
    while IFS='|' read -r s c; do [[ -n $s ]] && lg[$s]=$c; done <<<"$(sqlp "SELECT action, COUNT(*) FROM ld_opus_log
        WHERE job_id IN (SELECT id FROM ld_opus_job WHERE order_id = UNHEX('$oid') AND kind IS NULL) GROUP BY 1")"
    local sdone
    sdone=$(sql "SELECT COUNT(*) FROM ld_opus_job_step WHERE status = 'done' AND job_id IN (SELECT id FROM ld_opus_job WHERE order_id = UNHEX('$oid') AND kind IS NULL)")
    if (( ${lg[step.finished]:-0} < ${sdone:-0} )); then zeile ❌ "Opus: Protokoll" "${sdone} Schritte done, aber nur ${lg[step.finished]:-0} Einträge step.finished"
    else
        n=$(sql "SELECT COUNT(*) FROM ld_opus_log WHERE actor_type = 'user' AND (user_id IS NULL OR IFNULL(actor_name,'') = '')
                 AND job_id IN (SELECT id FROM ld_opus_job WHERE order_id = UNHEX('$oid') AND kind IS NULL)")
        if (( ${n:-0} )); then zeile ❌ "Opus: Protokoll" "$n Handeinträge ohne user_id/actor_name"
        elif (( jobs_done )); then
            # Abschluss der Sendung: shipment.finished (Versand) oder shipment.pickup_ready (Abholung, Opus 09.12.)
            local abschluss=""
            (( ${lg[shipment.finished]:-0} )) && abschluss=shipment.finished
            (( ${lg[shipment.pickup_ready]:-0} )) && abschluss=${abschluss:+$abschluss, }shipment.pickup_ready
            if [[ -n $abschluss ]] && (( ${lg[job.finished]:-0} )); then zeile ✅ "Opus: Protokoll" "step.finished ${lg[step.finished]:-0}, step.started ${lg[step.started]:-0}, $abschluss, job.finished"
            elif (( ${lg[job.finished]:-0} )); then zeile ❌ "Opus: Protokoll" "Job done, aber weder shipment.finished noch shipment.pickup_ready"
            else zeile ❌ "Opus: Protokoll" "Job done, aber job.finished fehlt"; fi
        else zeile – "Opus: Protokoll" "bisher step.started ${lg[step.started]:-0}, step.finished ${lg[step.finished]:-0}"; fi
    fi
    if [[ $rolle == D ]]; then
        if (( ${lg[step.blocked]:-0} == 0 )); then zeile – "Opus: Problem melden (D)" "noch kein step.blocked/unblocked/rerouted"
        else
            n=$(sql "SELECT COUNT(*) FROM ld_opus_log WHERE action = 'step.blocked' AND IFNULL(reason,'') = ''
                     AND job_id IN (SELECT id FROM ld_opus_job WHERE order_id = UNHEX('$oid') AND kind IS NULL)")
            if (( ${n:-0} )); then zeile ❌ "Opus: Problem melden (D)" "$n step.blocked ohne reason"
            elif (( ${lg[step.unblocked]:-0} > ${lg[step.blocked]:-0} )); then zeile ❌ "Opus: Problem melden (D)" "mehr unblocked (${lg[step.unblocked]}) als blocked (${lg[step.blocked]})"
            elif (( ${lg[step.unblocked]:-0} == 0 || ${lg[step.rerouted]:-0} == 0 )); then
                zeile – "Opus: Problem melden (D)" "blocked ${lg[step.blocked]}, unblocked ${lg[step.unblocked]:-0}, rerouted ${lg[step.rerouted]:-0} (noch nicht alles)"
            else zeile ✅ "Opus: Problem melden (D)" "blocked ${lg[step.blocked]}, unblocked ${lg[step.unblocked]}, rerouted ${lg[step.rerouted]} (mit reason)"; fi
        fi
    fi
}

# ---- Block Vectura (B, C, D, E) ---------------------------------------------------------------------------------
bl_vectura() {
    local erw
    case $rolle in B|C|P) erw=1 ;; D) erw=2 ;; E) erw=0 ;; esac
    # gezählt werden die Sendungen aus Opus (origin internal); von Hand angelegte (Vectura Schritt 6–8, z. B. „weiteres
    # Paket“ TEST-0002 an D) stehen getrennt daneben
    local n ok bad man
    read -r n ok bad man <<<"$(sqln "SELECT SUM(origin = 'internal'), SUM(origin = 'internal' AND status = 'shipped'), SUM(origin = 'internal' AND status = 'shipped' AND cancelled_at IS NOT NULL), SUM(origin <> 'internal')
        FROM ld_vectura_shipment WHERE $w AND IFNULL(complaint_id,'') = '' AND status <> 'cancelled'")"
    n=${n:-0}; ok=${ok:-0}; man=${man:-0}
    if [[ $rolle == E ]]; then
        if (( n + man )); then n=$((n + man)); zeile ❌ "Vectura: Sendungen" "Abholung, aber $n Sendung(en) angelegt (erwartet 0)"
        else zeile ✅ "Vectura: Sendungen" "keine (Abholung)"; fi
    elif (( n > erw )); then zeile ❌ "Vectura: Sendungen" "$n statt $erw Sendung(en)"
    elif (( n == 0 )); then zeile – "Vectura: Sendungen" "noch keine (erwartet $erw)"
    elif (( n < erw )); then zeile – "Vectura: Sendungen" "$n von $erw Sendung(en) (Teilsendung noch offen)"
    elif (( ok < n )); then zeile – "Vectura: Sendungen" "$n angelegt, davon $ok shipped"
    elif (( ${bad:-0} )); then zeile ❌ "Vectura: Sendungen" "Sendung shipped, aber storniert (cancelled_at gesetzt)"
    elif [[ $rolle == D ]] && (( ${sh_menge:-0} != 3 )); then zeile ❌ "Vectura: Sendungen" "2 Sendungen, Menge zusammen ${sh_menge:-0} statt 3"
    else zeile ✅ "Vectura: Sendungen" "$n shipped, origin internal${sh_menge:+, Menge $sh_menge}"; fi
    [[ $rolle != E ]] && (( man )) && zeile ✅ "Vectura: von Hand" "$man weitere Sendung(en) von Hand bzw. vom Lieferanten (Vectura Schritt 6–8)"
    # Gegenprobe order_delivery.tracking_codes
    if (( ok && erw )); then
        local tc nt
        tc=$(sql "SELECT IFNULL(JSON_UNQUOTE(JSON_EXTRACT(tracking_codes,'\$')),'') FROM order_delivery WHERE order_id = UNHEX('$oid') AND version_id = UNHEX('$live') LIMIT 1")
        nt=$(sql "SELECT COUNT(*) FROM ld_vectura_shipment WHERE $w AND IFNULL(complaint_id,'') = '' AND status = 'shipped' AND tracking_codes IS NOT NULL
                  AND CAST(tracking_codes AS CHAR) NOT LIKE '%TEST-%'")
        if [[ -z $tc || $tc == "[]" ]]; then zeile ❌ "Vectura: Sendungsnummer" "Sendung shipped, aber order_delivery.tracking_codes leer"
        elif (( ${nt:-0} )); then zeile – "Vectura: Sendungsnummer" "$nt Sendung(en) ohne Nummer „TEST-…“ (Testplan: Nummern mit TEST- beginnen)"
        else zeile ✅ "Vectura: Sendungsnummer" "in order_delivery.tracking_codes: $tc"; fi
    fi
    # Schadensfall und Ersatz (nur B)
    if [[ $rolle == B ]]; then
        local sd rf ref ers ersn ersst ersnr
        read -r sd rf ref <<<"$(sqln "SELECT COUNT(*), SUM(reported_at IS NOT NULL), SUM(IFNULL(carrier_reference,'') <> '') FROM ld_vectura_damage_report WHERE $w AND problem_type = 'transport_damage'")"
        if (( ${sd:-0} == 0 )); then zeile – "Vectura: Schadensfall" "noch keiner (Schritt 15)"
        elif (( ${rf:-0} == 0 )); then zeile – "Vectura: Schadensfall" "angelegt, noch nicht als gemeldet markiert"
        elif (( ${ref:-0} == 0 )); then zeile – "Vectura: Schadensfall" "gemeldet, carrier_reference noch leer"
        else zeile ✅ "Vectura: Schadensfall" "transport_damage gemeldet, carrier_reference gefüllt"; fi
        read -r ers ersn ersst <<<"$(sqln "SELECT COUNT(*), SUM(IFNULL(complaint_number,'') = ''), SUM(status = 'shipped') FROM ld_vectura_shipment WHERE $w AND IFNULL(complaint_id,'') <> ''")"
        if (( ${ers:-0} == 0 )); then zeile – "Vectura: Ersatzsendung" "noch keine"
        elif (( ${ersn:-0} )); then zeile ❌ "Vectura: Ersatzsendung" "Sendung mit complaint_id, aber ohne complaint_number"
        elif (( ${ersst:-0} == 0 )); then zeile – "Vectura: Ersatzsendung" "$ers angelegt, noch nicht shipped"
        else zeile ✅ "Vectura: Ersatzsendung" "$ersst shipped, mit Reklamationsnummer"; fi
    fi
    # Mails (Betreff deutsch, Anrede siehe Mail-Vorlagen)
    if (( ! mailok )); then zeile – "Vectura: Mails" "MailCatcher nicht erreichbar"; else
        local mu ma me en
        mu=$(mailanz "^Ihre Sendung zur Bestellung ${nr}( |\$)"); ma=$(mailanz "^Ihre Bestellung ${nr} ist abholbereit")
        me=$(mailanz "^Ersatzlieferung zu Reklamation .*Bestellung ${nr}( |\$)")
        en=$(mailanz "^Your (shipment|order|package|delivery).*${nr}( |\$)")
        (( ${en:-0} )) && zeile ❌ "Vectura: Mails" "$en Mail(s) mit englischem Betreff (Your …) an die deutsche Bestellung"
        case $rolle in
            B|C|D|P) if (( mu >= ok && ok > 0 )); then zeile ✅ "Vectura: Mails" "$mu „Ihre Sendung … ist unterwegs“ (erwartet $ok)"
                   elif (( ok == 0 )); then zeile – "Vectura: Mails" "noch keine Sendung, keine Mail"
                   else zeile – "Vectura: Mails" "$mu von $ok „Ihre Sendung … ist unterwegs“ (evtl. noch nicht versendet)"; fi ;;
            E) (( ma )) && zeile ✅ "Vectura: Mails" "$ma „Ihre Bestellung $nr ist abholbereit“" || zeile – "Vectura: Mails" "noch keine Mail „abholbereit“" ;;
        esac
        [[ $rolle == B ]] && (( ${ers:-0} )) && { (( me )) && zeile ✅ "Vectura: Mail Ersatz" "$me „Ersatzlieferung zu Reklamation …“" || zeile – "Vectura: Mail Ersatz" "Ersatzsendung da, Mail noch nicht"; }
    fi
}

# ---- Block LieferLotse (A) ------------------------------------------------------------------------------------
bl_lieferlotse() {
    local datei="$lldir/outbox/$nr-COMDATEK.json" sdt
    sdt=$(sql "SELECT COUNT(*) FROM ld_ordo_supplier_order WHERE ordo_order_id = UNHEX('${akte:-00}') AND status IN ('sent','confirmed','shipped','completed')")
    if docker exec "$container" test -s "$datei"; then zeile ✅ "LieferLotse: Ausgang" "$nr-COMDATEK.json liegt in outbox"
    elif (( ${sdt:-0} )); then zeile ❌ "LieferLotse: Ausgang" "Bestellung gesendet, aber $nr-COMDATEK.json fehlt/leer in outbox"
    else zeile – "LieferLotse: Ausgang" "noch keine Bestelldatei (Bestellung noch nicht gesendet)"; fi
    local t s c ae ak err=0 dup=0 unm=0 proc="" ohne=0
    declare -A mt_=()
    while IFS='|' read -r t s c ae; do
        [[ -z $t ]] && continue
        case $s in
            error) err=$((err + c)) ;;
            duplicate) dup=$((dup + c)) ;;
            unmatched) unm=$((unm + c)) ;;
            processed) mt_[$t]=$c; (( ae )) && ohne=$((ohne + ae)) ;;
        esac
    done <<<"$(sqlp "SELECT type, status, COUNT(*), SUM(order_id IS NULL) FROM ld_supplier_message
                     WHERE order_number = '$nr' AND supplier_id = UNHEX('$comdatek') GROUP BY 1, 2")"
    if (( err )); then zeile ❌ "LieferLotse: Meldungen" "$err Meldung(en) mit Status error"
    elif (( ohne )); then zeile ❌ "LieferLotse: Meldungen" "$ohne verarbeitete Meldung(en) ohne order_id"
    elif (( ${mt_[confirmation]:-0} && ${mt_[shipment]:-0} )); then
        zeile ✅ "LieferLotse: Meldungen" "confirmation ${mt_[confirmation]}, shipment ${mt_[shipment]} verarbeitet"
    else
        zeile – "LieferLotse: Meldungen" "noch nicht alle: confirmation ${mt_[confirmation]:-0}, shipment ${mt_[shipment]:-0} verarbeitet"
    fi
    # Doppelte Datei (Schritt 7): LieferLotse legt die Zeile ohne order_number an, erkennbar am selben file_hash
    dup=$(sql "SELECT COUNT(*) FROM ld_supplier_message d WHERE d.status = 'duplicate' AND d.supplier_id = UNHEX('$comdatek')
               AND d.file_hash IN (SELECT m.file_hash FROM ld_supplier_message m WHERE m.order_number = '$nr' AND m.supplier_id = UNHEX('$comdatek'))")
    (( ${dup:-0} == 1 )) && zeile ✅ "LieferLotse: Doppelte Datei" "1 Zeile duplicate (Schritt 7), ohne Bestellnummer, erkannt am file_hash"
    (( unm )) && zeile – "LieferLotse: Meldungen" "$unm Meldung(en) unmatched (nach Schritt 8 aufräumen)"
    (( dup > 1 )) && zeile – "LieferLotse: Meldungen" "$dup duplicate (erwartet 1, falls Schritt 7 einmal gemacht)"
    local fe
    fe=$(docker exec "$container" sh -c "ls '$lldir/error' 2>/dev/null | wc -l" 2>/dev/null | tr -d '[:space:]')
    (( ${fe:-0} )) && zeile – "LieferLotse: error-Ordner" "$fe Datei(en) in COMDATEK/error (nach Schritt 8 aufräumen)"
}

# ---- Block Partnerportal (P) ----------------------------------------------------------------------------------
bl_portal() {
    local kid kname fn
    read -r kid kname <<<"$(sqln "SELECT HEX(c.id), c.name FROM ld_partnerportal_commission_assignment a JOIN ld_partnerportal_commission c ON c.id = a.commission_id
                                 WHERE a.order_id = UNHEX('$oid') AND a.order_line_item_id IS NULL LIMIT 1")"
    if [[ -z $kid ]]; then zeile – "Portal: Kommission" "noch keine Kommission der ganzen Bestellung zugeordnet"
    elif [[ $kname == "Messe Fr"*"hjahr" ]]; then zeile ✅ "Portal: Kommission" "„$kname“ (ganze Bestellung)"
    else zeile ❌ "Portal: Kommission" "heißt „$kname“, erwartet „Messe Frühjahr“"; fi

    local ref snd note nm
    IFS='|' read -r nm ref snd note <<<"$(sqlp "SELECT IFNULL(custom_fields->>'\$.ld_partnerportal_commission.name',''), IFNULL(custom_fields->>'\$.ld_partnerportal_reference',''),
        IFNULL(NULLIF(custom_fields->>'\$.ld_shipping_sender.company',''), IFNULL(custom_fields->>'\$.ld_shipping_sender.name','')),
        IFNULL(custom_fields->>'\$.ld_customer_delivery_note','') FROM \`order\` WHERE id = UNHEX('$oid') AND version_id = UNHEX('$live')")"
    if [[ -z $nm ]]; then zeile – "Portal: Abbild Kommission" "custom_fields enthält noch keine ld_partnerportal_commission"
    elif [[ -n $kname && $nm != "$kname" ]]; then zeile ❌ "Portal: Abbild Kommission" "Abbild „$nm“ ≠ Kommission „$kname“"
    else zeile ✅ "Portal: Abbild Kommission" "name = „$nm“"; fi
    if [[ -z $ref ]]; then zeile – "Portal: Referenz" "ld_partnerportal_reference noch leer"
    elif [[ $ref == "PO-4711" ]]; then zeile ✅ "Portal: Referenz" "PO-4711"
    else zeile ❌ "Portal: Referenz" "„$ref“ statt „PO-4711“"; fi
    [[ -n $snd ]] && zeile ✅ "Portal: Absender" "ld_shipping_sender: $snd" || zeile – "Portal: Absender" "ld_shipping_sender noch nicht gesetzt"
    if [[ -z $note ]]; then zeile – "Portal: Lieferschein" "ld_customer_delivery_note noch leer"
    else
        fn=$(sql "SELECT COUNT(*) FROM media WHERE id = UNHEX('$note')")
        (( ${fn:-0} )) && zeile ✅ "Portal: Lieferschein" "Media vorhanden" || zeile ❌ "Portal: Lieferschein" "Media-ID $note existiert nicht in media"
    fi

    # Verlauf der Kommission
    if [[ -n $kid ]]; then
        local cr as un asn
        read -r cr as un asn <<<"$(sqln "SELECT SUM(action = 'created'), SUM(action = 'assigned' AND actor_type = 'customer'), SUM(action = 'unassigned'),
                SUM(action IN ('assigned','unassigned') AND IFNULL(payload->>'\$.orderNumber','') = '') FROM ld_partnerportal_commission_log WHERE commission_id = UNHEX('$kid')")"
        if (( ${cr:-0} == 0 )); then zeile ❌ "Portal: Verlauf" "Kommission ohne Eintrag created"
        elif (( ${asn:-0} )); then zeile ❌ "Portal: Verlauf" "$asn assigned/unassigned ohne payload.orderNumber"
        elif (( ${as:-0} == 0 )); then zeile ❌ "Portal: Verlauf" "Bestellung zugeordnet, aber kein assigned (customer) im Verlauf"
        elif (( ${un:-0} == 0 )); then zeile – "Portal: Verlauf" "created, assigned vorhanden; unassigned (Schritt 10) noch nicht"
        else zeile ✅ "Portal: Verlauf" "created, assigned ${as}, unassigned ${un}"; fi
    fi

    # Benutzer und Einladung (Firmenkonto des Kunden)
    local firma
    firma=$(sql "SELECT HEX(m.company_id) FROM ld_partnerportal_member m JOIN order_customer oc ON oc.customer_id = m.customer_id
                 WHERE oc.order_id = UNHEX('$oid') AND oc.order_version_id = UNHEX('$live') LIMIT 1")
    if [[ -z $firma ]]; then zeile – "Portal: Benutzer" "Kunde hat kein Firmenkonto im Portal"; return; fi
    local ow
    ow=$(sql "SELECT COUNT(*) FROM ld_partnerportal_member WHERE company_id = UNHEX('$firma') AND role = 'owner' AND status = 'active' AND active = 1")
    if (( ${ow:-0} == 1 )); then zeile ✅ "Portal: Inhaber" "genau ein owner, active"
    elif (( ${ow:-0} > 1 )); then zeile ❌ "Portal: Inhaber" "$ow aktive owner (erwartet 1)"
    else zeile – "Portal: Inhaber" "kein aktiver owner"; fi
    local mem mst mac mact mrole mail anz
    while IFS='|' read -r mem mrole mst mac mact mail; do
        [[ -z $mem ]] && continue
        if [[ $mst == active && $mac == 0 ]]; then zeile ❌ "Portal: $mail" "status active, aber active = 0"
        elif [[ $mst == disabled && $mac == 1 ]]; then zeile ❌ "Portal: $mail" "status disabled, aber active = 1"
        elif [[ $mst == active && -z $mact ]]; then zeile ❌ "Portal: $mail" "active, aber activated_at leer"
        elif [[ $mst == active ]]; then zeile ✅ "Portal: $mail" "employee active, aktiviert $mact"
        else zeile – "Portal: $mail" "Status $mst (noch nicht aktiviert/gesperrt)"; fi
        if (( mailok )); then
            anz=$(awk -F'\t' -v e="${mail,,}" 'index($1, e) && $2 ~ /^Einladung ins Partnerportal/ {n++} END {print n+0}' "$mt")
            (( anz == 1 )) && zeile ✅ "Portal: Einladungsmail" "1 an $mail" || zeile – "Portal: Einladungsmail" "$anz an $mail (erwartet 1)"
        fi
    done <<<"$(sqlp "SELECT HEX(m.id), m.role, m.status, m.active, IFNULL(m.activated_at,''), IFNULL(c.email,'') FROM ld_partnerportal_member m
                     LEFT JOIN customer c ON c.id = m.customer_id WHERE m.company_id = UNHEX('$firma') AND m.role = 'employee' AND m.status <> 'removed'")"
}

# ---- Schleife über die Bestellungen ---------------------------------------------------------------------------
if (( testphase && ${#auftraege[@]} == 0 )); then
    echo "Keine Bestellungen mit Kommentar $muster-… gefunden (die Tester haben noch nicht bestellt)."
    echo
    bl_schutz
fi

for eintrag in "${auftraege[@]}"; do
    rolle=${eintrag%%|*}; nr=${eintrag#*|}
    [[ $nr =~ ^[0-9A-Za-z-]+$ ]] || { echo "Ungültige Bestellnummer: $nr" >&2; exit 2; }
    o=$(sqlp "SELECT HEX(o.id), o.order_date_time, IFNULL(l.code,'?'), IFNULL(oc.email,''), IFNULL(sm.technical_name,''), IFNULL(o.customer_comment,'')
             FROM \`order\` o
             LEFT JOIN language la ON la.id = o.language_id LEFT JOIN locale l ON l.id = la.locale_id
             LEFT JOIN order_customer oc ON oc.order_id = o.id AND oc.order_version_id = o.version_id
             LEFT JOIN state_machine_state sm ON sm.id = o.state_id
             WHERE o.order_number = '$nr' AND o.version_id = UNHEX('$live') LIMIT 1")
    echo "Bestellung $nr"
    if [[ -z $o ]]; then zeile ❌ "Bestellung" "nicht gefunden"; echo; continue; fi
    IFS='|' read -r oid datum sprache email status kommentar <<<"$o"
    zeile ✅ "Bestellung" "vom ${datum%% *}, Sprache $sprache, Status $status"
    [[ $sprache == de-DE ]] || zeile – "Sprache" "nicht de-DE: Kundenmails kommen nicht auf Deutsch"
    w="order_id = UNHEX('$oid')"

    # Rolle: ausdrücklich angegeben, sonst aus dem Kommentar UMGEBUNG-TESTPHASE-<Buchstabe>
    if [[ -z $rolle && ${kommentar// /} =~ ^UMGEBUNG-(TESTPHASE|PROBE)-([A-EP])$ ]]; then rolle=${BASH_REMATCH[2]}; fi
    if [[ -n $rolle ]]; then
        case $rolle in
            A) bt="Comdatek-Position mit Druckdatei" ;; B) bt="intern mit Versand" ;; C) bt="intern mit Versand und Rechnung" ;;
            D) bt="intern, Menge 3, Teilsendung" ;; E) bt="intern, Menge 1, Abholung" ;; P) bt="Partnerportal-Bestellung" ;;
        esac
        zeile ✅ "Rolle" "$rolle ($bt)"
        if [[ ${kommentar// /} == "UMGEBUNG-PROBE-$rolle" ]]; then zeile – "Kommentar" "UMGEBUNG-PROBE-$rolle (Probedurchlauf, bleibt beim Aufräumen der Tests stehen)"
        elif [[ ${kommentar// /} != "UMGEBUNG-TESTPHASE-$rolle" ]]; then zeile – "Kommentar" "trägt nicht UMGEBUNG-TESTPHASE-$rolle (Aufräumen der Tests könnte sie löschen)"; fi
    fi

    # Ordo-Akte und Positionen
    akte=$(sql "SELECT HEX(id) FROM ld_ordo_order WHERE $w AND order_version_id = UNHEX('$live') LIMIT 1")
    if [[ -n $akte ]]; then
        zeile ✅ "Ordo-Akte" "vorhanden"
        read -r pos ohne <<<"$(sqln "SELECT COUNT(*), SUM(stage_id IS NULL) FROM ld_ordo_position WHERE ordo_order_id = UNHEX('$akte')")"
        stufen=$(sql "SELECT GROUP_CONCAT(DISTINCT COALESCE(t.name, d.name, s.technical_name) SEPARATOR ', ')
                      FROM ld_ordo_position p JOIN ld_ordo_stage s ON s.id = p.stage_id
                      LEFT JOIN ld_ordo_stage_translation t ON t.ld_ordo_stage_id = s.id
                           AND t.language_id = (SELECT language_id FROM \`order\` WHERE id = UNHEX('$oid') AND version_id = UNHEX('$live'))
                      LEFT JOIN ld_ordo_stage_translation d ON d.ld_ordo_stage_id = s.id AND d.language_id = UNHEX('2fbb5fe2e29a4d70aa5854ce7ce3e20b')
                      WHERE p.ordo_order_id = UNHEX('$akte')" || true)
        if (( ${pos:-0} == 0 )); then zeile ❌ "Positionen" "keine Ordo-Positionen"
        elif (( ${ohne:-0} > 0 )) && [[ $datum < 2026-12-03 ]]; then zeile – "Positionen" "$pos, davon $ohne ohne Stufe (Bestellung vor 03.12., als es noch keine Stufen gab)"
        elif (( ${ohne:-0} > 0 )); then zeile ❌ "Positionen" "$pos, davon $ohne ohne Stufe"
        else zeile ✅ "Positionen" "$pos, Stufe: ${stufen:-?}"; fi
    else
        zeile ❌ "Ordo-Akte" "fehlt"
    fi

    # Proba, Opus, Vectura
    read -r n st <<<"$(sqln "SELECT COUNT(*), IFNULL(GROUP_CONCAT(DISTINCT status),'') FROM ld_proba_artwork WHERE $w AND order_version_id = UNHEX('$live')")"
    (( ${n:-0} )) && zeile ✅ "Proba-Akte" "$n ($st)" || zeile – "Proba-Akte" "keine (keine Druckdaten-Position?)"
    # Übergabe an Opus bzw. Lieferanten: eine aktuelle Übergabe mit Status failed ist ein Fehler (Probedurchlauf 09.12.)
    while IFS='|' read -r hz hs hn hm; do
        [[ -z $hz ]] && continue
        if [[ $hs == failed ]]; then zeile ❌ "Proba: Übergabe" "$hz an $hn fehlgeschlagen: ${hm:0:140}"
        else zeile ✅ "Proba: Übergabe" "$hz an $hn"; fi
    done <<<"$(sqlp "SELECT COUNT(*), h.status, IFNULL(h.supplier_name, h.target), IFNULL(JSON_UNQUOTE(JSON_EXTRACT(h.result,'\$.message')),'')
                     FROM ld_proba_handover h JOIN ld_proba_artwork a ON a.id = h.artwork_id
                     WHERE a.$w AND a.order_version_id = UNHEX('$live') AND h.superseded_at IS NULL GROUP BY 2, 3, 4")"
    read -r n st <<<"$(sqln "SELECT COUNT(*), IFNULL(GROUP_CONCAT(DISTINCT CONCAT(job_number,' ',status) SEPARATOR ', '),'') FROM ld_opus_job WHERE $w")"
    (( ${n:-0} )) && zeile ✅ "Opus-Job" "$st" || zeile – "Opus-Job" "keiner (keine interne Position?)"
    read -r n st <<<"$(sqln "SELECT COUNT(*), IFNULL(GROUP_CONCAT(DISTINCT status),'') FROM ld_vectura_shipment WHERE $w")"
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
    if [[ $rolle == C ]]; then
        rnr=$(sql "SELECT GROUP_CONCAT(d.document_number SEPARATOR ', ') FROM document d JOIN document_type dt ON dt.id = d.document_type_id WHERE d.$w AND dt.technical_name = 'invoice'")
        (( ${rechnung:-0} )) && zeile ✅ "Pecunia: Rechnung" "$rechnung Rechnung(en): ${rnr:-?}" || zeile – "Pecunia: Rechnung" "noch keine (Ordo Schritt 12, Dokumente → Rechnung)"
    fi

    # Rollenabhängige Blöcke je Plugin (nur mit Rolle)
    if [[ -n $rolle ]]; then
        read -r sh_n sh_menge <<<"$(sqln "SELECT COUNT(*), IFNULL(SUM((SELECT SUM(jt.q) FROM JSON_TABLE(s.line_items, '\$[*]' COLUMNS(q INT PATH '\$.quantity')) jt)), 0)
                                          FROM ld_vectura_shipment s WHERE s.$w AND s.status = 'shipped' AND s.cancelled_at IS NULL AND IFNULL(s.complaint_id,'') = ''")"
        best_menge=$(sql "SELECT IFNULL(SUM(quantity),0) FROM order_line_item WHERE order_id = UNHEX('$oid') AND version_id = UNHEX('$live') AND type = 'product'")
        bl_mensura
        bl_ordo
        [[ $rolle =~ ^[B-EP]$ ]] && bl_opus
        [[ $rolle =~ ^[B-EP]$ ]] && bl_vectura
        [[ $rolle == A ]] && bl_lieferlotse
        [[ $rolle == P ]] && bl_portal
        bl_schutz_noetig=1
    fi

    # Kundenmails im MailCatcher (an die Adresse der Bestellung, Betreff oder Empfänger passend)
    if [[ ! -s $mails ]]; then zeile ❌ "Kundenmails" "MailCatcher nicht erreichbar ($mailcatcher)"
    elif [[ -n $email ]]; then
        anz=$(awk -F'\t' -v e="${email,,}" 'index($1, e) {n++} END {print n+0}' "$mt")
        (( anz )) && zeile ✅ "Kundenmails" "$anz an $email" || zeile ❌ "Kundenmails" "keine an $email"
    fi
    echo
done

# Schutzprüfung einmal je Lauf, sobald Rollen im Spiel sind
[[ ${bl_schutz_noetig:-0} == 1 ]] && bl_schutz

if (( fehler )); then echo "Ergebnis: ❌ mindestens eine Prüfung fehlgeschlagen"; exit 1; fi
echo "Ergebnis: ✅ alles stimmig"

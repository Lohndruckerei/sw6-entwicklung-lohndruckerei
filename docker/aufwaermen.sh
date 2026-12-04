#!/usr/bin/env bash
# Storefront nach cache:clear aufwärmen (Befund I10 vom 2026-12-04: kalte Seiten brauchen 5–8 s).
#
# Ruft die Startseite und alle Kategorie- und Erlebniswelt-Seiten des Storefront-Kanals einmal nacheinander als Gast auf,
# damit der HTTP-Cache gefüllt ist. Mit --alle auch alle Produktseiten. Shopware 6.7 hat dafür keinen eigenen Befehl mehr
# (http:cache:warm:up gibt es nicht mehr). Läuft nacheinander und mit niedriger Priorität, um die VM zu schonen.
#
# Aufruf auf LD-DEV:  ~/projekte/sw6-entwicklung-lohndruckerei/docker/aufwaermen.sh [--alle] [--still]
# docker/sw startet es nach einem erfolgreichen cache:clear selbst im Hintergrund (abschalten mit SW_WARMUP=0).
set -uo pipefail

# Nur ein Aufwärmen gleichzeitig: läuft schon eins (z. B. nach dem cache:clear einer anderen Sitzung), still beenden.
exec 8>"/tmp/lohndruckerei-aufwaermen.lock"
flock -n 8 || exit 0

container=${SW_CONTAINER:-shopware}
host=${SW_HOST:-ld-dev.lan}
routes="'frontend.navigation.page','frontend.landing.page'"
still=0
for a in "$@"; do
    case $a in
        --alle) routes="$routes,'frontend.detail.page'" ;;
        --still) still=1 ;;
    esac
done

# Zugangsdaten nicht hier im Skript: die Abfrage nimmt DATABASE_URL aus der .env des Shops im Container.
sql="SELECT CONCAT('/', u.seo_path_info) FROM seo_url u
    JOIN sales_channel_domain d ON d.sales_channel_id = u.sales_channel_id AND d.language_id = u.language_id
    WHERE u.is_canonical = 1 AND u.is_deleted = 0 AND u.route_name IN ($routes)
      AND d.url = 'http://$host'"
urls=$(docker exec "$container" sh -c '
    url=$(grep -h "^DATABASE_URL=" /var/www/html/.env.local /var/www/html/.env 2>/dev/null | head -1 | cut -d= -f2- | tr -d "\"")
    rest=${url#*://}; cred=${rest%%@*}; hostdb=${rest#*@}
    MYSQL_PWD=${cred#*:} mysql -u"${cred%%:*}" -h"${hostdb%%[:/]*}" -N "${hostdb##*/}" -e "$1"' sh "$sql" 2>/dev/null)

start=$(date +%s); n=0; langsam=0; fehler=0
while read -r u; do
    [ -n "$u" ] || continue
    r=$(nice -n 10 curl -s -o /dev/null -w '%{http_code} %{time_total}' --max-time 60 \
        --resolve "$host:80:127.0.0.1" "http://$host$u") || r="000 0"
    code=${r% *}; t=${r#* }
    n=$((n + 1))
    case $code in 200|301|302) ;; *) fehler=$((fehler + 1)); [ $still = 1 ] || echo "  $code $u" ;; esac
    awk "BEGIN{exit !($t > 3)}" && langsam=$((langsam + 1))
done <<< "/
$urls"

[ $still = 1 ] || echo "aufgewärmt: $n Seiten in $(( $(date +%s) - start )) s, davon $langsam über 3 s, $fehler mit Fehler"

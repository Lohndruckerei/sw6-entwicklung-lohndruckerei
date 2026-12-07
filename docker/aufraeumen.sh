#!/usr/bin/env bash
# Veraltete Cache-Ordner im Shop-Container löschen und alte Logs sichern (Wartung, Frage wart-30-3 vom 2026-12-07).
#
# Jede Änderung an Plugins oder Branches erzeugt in var/cache einen neuen Ordner prod_<hash>; die alten bleiben liegen
# (am 2026-12-07: 16 Ordner, 388 MB, nur einer davon aktuell). Dieses Skript
#   - löscht var/cache/prod_* außer dem aktuellen (laut `bin/console about`) und allem, was in der letzten Stunde benutzt
#     wurde. Diese Ordner sind reine Zwischenspeicher, Shopware baut sie bei Bedarf neu;
#   - löscht Logs NICHT einfach: var/log/dev.log (3 Tage unverändert) und var/log/*.log (älter als 14 Tage) werden erst
#     nach docker/backups/logs/logs-<datum>.tar.gz gesichert und nur nach erfolgreicher Sicherung im Container entfernt
#     (Wunsch des Benutzers 2026-12-07: nichts löschen, was man noch brauchen könnte).
# Aktueller Cache, Datenbank und Plugin-Ordner bleiben unberührt. Der Cache-Teil läuft über docker/sw, also mit der
# gemeinsamen Sperre: kein Zusammenstoß mit cache:clear oder einem Build.
#
# Aufruf auf LD-DEV:  ~/projekte/sw6-entwicklung-lohndruckerei/docker/aufraeumen.sh [--probe]
#   --probe  nur anzeigen, was gelöscht bzw. gesichert würde
set -euo pipefail

probe=0
[[ ${1:-} == --probe ]] && probe=1
dir="$(dirname "$(readlink -f "$0")")"
container=${SW_CONTAINER:-shopware}
html=/var/www/html

# 1) Logs sichern, dann im Container entfernen (keine Sperre nötig, Logs gehören nicht zum Cache)
logs=$(docker exec "$container" sh -c "cd $html && { find var/log -maxdepth 1 -name dev.log -mtime +3; find var/log -maxdepth 1 -name '*.log' -mtime +14; } | sort -u")
if [[ -z $logs ]]; then
    echo "Logs: nichts zu sichern."
elif (( probe )); then
    echo "Logs, die gesichert und entfernt würden:"; sed 's/^/  /' <<<"$logs"
else
    mkdir -p "$dir/backups/logs"
    ziel="$dir/backups/logs/logs-$(date +%F-%H%M).tar.gz"
    # shellcheck disable=SC2086  # Dateinamen ohne Leerzeichen, bewusst getrennt
    docker exec "$container" tar -C "$html" -czf - $logs > "$ziel"
    if tar -tzf "$ziel" > /dev/null && [[ $(tar -tzf "$ziel" | wc -l) -eq $(wc -l <<<"$logs") ]]; then
        # shellcheck disable=SC2086
        docker exec -u www-data "$container" sh -c "cd $html && rm -f -- $(tr '\n' ' ' <<<"$logs")"
        echo "Logs: $(wc -l <<<"$logs") Dateien gesichert nach $ziel und im Container entfernt."
    else
        echo "Logs: Sicherung unvollständig, nichts entfernt ($ziel prüfen)." >&2
    fi
fi

# 2) Veraltete Cache-Ordner löschen (über die Sperre)
# shellcheck disable=SC2016  # wird im Container ausgewertet
"$dir/sw" "PROBE=$probe; "'
set -eu
aktuell=$(php bin/console about 2>/dev/null | sed -n "s#.*Cache directory *\./var/cache/\(prod_[0-9a-z]*\).*#\1#p")
if [ -z "$aktuell" ]; then echo "aufraeumen: aktueller Cache-Ordner nicht ermittelt, breche ab" >&2; exit 1; fi
echo "Aktueller Cache: $aktuell"
liste=$(find var/cache -maxdepth 1 -type d -name "prod_*" ! -name "$aktuell" -mmin +60 | sort)
if [ -z "$liste" ]; then echo "Cache: nichts zu löschen."; exit 0; fi
for p in $liste; do echo "  $(du -sh "$p" | cut -f1)	$p"; done
if [ "$PROBE" = 1 ]; then echo "(Probe: nichts gelöscht)"; exit 0; fi
vorher=$(du -sm var/cache | cut -f1)
for p in $liste; do rm -rf -- "$p"; done
echo "Cache: $(echo "$liste" | wc -l) veraltete Ordner gelöscht, $((vorher - $(du -sm var/cache | cut -f1))) MB frei."
'

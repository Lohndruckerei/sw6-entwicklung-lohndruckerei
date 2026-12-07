#!/usr/bin/env bash
# Veraltete Cache-Ordner und alte Logs im Shop-Container löschen (Wartung, Frage wart-30-3 vom 2026-12-07).
#
# Jede Änderung an Plugins oder Branches erzeugt in var/cache einen neuen Ordner prod_<hash>; die alten bleiben liegen
# (am 2026-12-07: 16 Ordner, 388 MB, nur einer davon aktuell). Dieses Skript löscht:
#   - var/cache/prod_* außer dem aktuellen (laut `bin/console about`) und allem, was in der letzten Stunde benutzt wurde
#   - var/log/dev.log, wenn es seit 3 Tagen nicht mehr geschrieben wurde (der Shop läuft mit APP_ENV=prod)
#   - var/log/*.log, die älter als 14 Tage sind
# Inhalte des aktuellen Caches, Datenbank und Plugin-Ordner bleiben unberührt. Läuft über docker/sw, also mit der
# gemeinsamen Sperre: kein Zusammenstoß mit cache:clear oder einem Build.
#
# Aufruf auf LD-DEV:  ~/projekte/sw6-entwicklung-lohndruckerei/docker/aufraeumen.sh [--probe]
#   --probe  nur anzeigen, was gelöscht würde
set -euo pipefail

probe=0
[[ ${1:-} == --probe ]] && probe=1
sw="$(dirname "$(readlink -f "$0")")/sw"

# shellcheck disable=SC2016  # wird im Container ausgewertet
"$sw" "PROBE=$probe; "'
set -eu
aktuell=$(php bin/console about 2>/dev/null | sed -n "s#.*Cache directory *\./var/cache/\(prod_[0-9a-z]*\).*#\1#p")
if [ -z "$aktuell" ]; then echo "aufraeumen: aktueller Cache-Ordner nicht ermittelt, breche ab" >&2; exit 1; fi
vorher=$(du -sm var/cache var/log | awk "{s+=\$1} END {print s}")
echo "Aktueller Cache: $aktuell"
liste=$( { find var/cache -maxdepth 1 -type d -name "prod_*" ! -name "$aktuell" -mmin +60;
           find var/log -maxdepth 1 -name dev.log -mtime +3;
           find var/log -maxdepth 1 -name "*.log" -mtime +14; } | sort -u)
if [ -z "$liste" ]; then echo "Nichts zu löschen."; exit 0; fi
for p in $liste; do echo "  $(du -sh "$p" | cut -f1)	$p"; done
if [ "$PROBE" = 1 ]; then echo "(Probe: nichts gelöscht)"; exit 0; fi
for p in $liste; do rm -rf -- "$p"; done
nachher=$(du -sm var/cache var/log | awk "{s+=\$1} END {print s}")
echo "Gelöscht: $(echo "$liste" | wc -l) Einträge, $((vorher - nachher)) MB frei."
'

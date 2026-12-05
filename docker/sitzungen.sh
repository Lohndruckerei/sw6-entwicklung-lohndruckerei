#!/usr/bin/env bash
# Laufende Claude-Code-Sitzungen auf LD-DEV anzeigen: Ordner, Arbeitsspeicher, Laufzeit, CPU.
# Aufruf: ~/projekte/sw6-entwicklung-lohndruckerei/docker/sitzungen.sh        (einmal)
#         ~/projekte/sw6-entwicklung-lohndruckerei/docker/sitzungen.sh -w     (alle 10 s neu, Ende mit Strg-C)
# Die Titel der Sitzungen kennt nur die App; hier steht der Arbeitsordner.
zeigen() {
    printf '%-7s %7s %5s %12s  %s\n' PID RAM CPU% LAUFZEIT ORDNER
    ps -eo pid=,rss=,pcpu=,etime=,args= | awk '/ccd-cli/ && !/awk/' | while read -r pid rss cpu et rest; do
        dir=$(readlink "/proc/$pid/cwd" 2>/dev/null); dir=${dir#$HOME/projekte/}
        dir=${dir/sw6-entwicklung-lohndruckerei\//}
        printf '%-7s %6dM %5s %12s  %s\n' "$pid" $((rss / 1024)) "$cpu" "$et" "$dir"
    done | sort -k5
    ps -eo rss=,args= | awk '/ccd-cli/ && !/awk/ {n++; s+=$1} END {printf "\n%d Sitzungen, zusammen %.1f GB\n", n, s/1048576}'
    free -h | awk 'NR==2 {print "Arbeitsspeicher: " $3 " belegt, " $7 " verfügbar"}'
}
if [[ ${1:-} == -w ]]; then
    while true; do clear; date '+%H:%M:%S'; zeigen; sleep 10; done
else
    zeigen
fi

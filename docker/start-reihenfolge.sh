#!/bin/bash
# Startreihenfolge nach einem Neustart der VM LD-DEV (2026-12-23, Umgebung LD-DEV).
# Läuft per Crontab „@reboot“. Docker startet beide Shop-Container gleichzeitig; zusammen überlasten sie die
# langsame NAS-Platte. Das Skript hält den Stickerzauber-Shop an, bis der Lohndruckerei-Shop antwortet, und startet
# ihn danach wieder. Es ändert nichts am Stickerzauber-Projekt selbst, nur die Reihenfolge beim Hochfahren.
# Protokoll: docker/backups/start-reihenfolge.log

LD=shopware
SZ=shopware-stickerzauber
MAX=1800   # höchstens 30 Minuten auf den LD-Shop warten
LOG="$(dirname "$(readlink -f "$0")")/backups/start-reihenfolge.log"

log() { echo "$(date '+%F %T') $*" >> "$LOG"; }

ld_bereit() {
    local code
    code=$(curl -s -o /dev/null -m 10 -w '%{http_code}' -H 'Host: ld-dev.lan' http://localhost/admin)
    [ "$code" = "200" ]
}

log "Start nach VM-Neustart"

# Docker-Dienst abwarten
for _ in $(seq 1 60); do docker info >/dev/null 2>&1 && break; sleep 5; done

if ld_bereit; then
    log "LD-Shop antwortet schon, nichts zu tun"
    exit 0
fi

sz_angehalten=0
if docker inspect -f '{{.State.Running}}' "$SZ" 2>/dev/null | grep -q true; then
    docker stop -t 180 "$SZ" >/dev/null && sz_angehalten=1 && log "$SZ angehalten, bis $LD läuft"
fi

start=$(date +%s)
until ld_bereit; do
    if [ $(( $(date +%s) - start )) -ge $MAX ]; then
        log "LD-Shop nach $MAX s noch nicht bereit, starte $SZ trotzdem"
        break
    fi
    sleep 15
done
ld_bereit && log "LD-Shop bereit nach $(( $(date +%s) - start )) s"

if [ "$sz_angehalten" = 1 ]; then
    docker start "$SZ" >/dev/null && log "$SZ wieder gestartet"
fi

#!/bin/sh
# Startet den MailCatcher im Container neu, wenn er nicht mehr läuft (Testtag 15.12., Befund B4).
# Aufruf per crontab von claude_ai auf LD-DEV alle 5 Minuten.
docker inspect -f '{{.State.Running}}' shopware 2>/dev/null | grep -q true || exit 0
docker exec shopware pgrep -f 'bin/mailcatcher' >/dev/null 2>&1 && exit 0
docker exec -d shopware sudo /usr/bin/env mailcatcher --ip=0.0.0.0
echo "$(date '+%F %T') MailCatcher neu gestartet" >> "$HOME/projekte/sw6-entwicklung-lohndruckerei/docker/backups/mailcatcher-waechter.log"

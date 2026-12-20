#!/bin/sh
# Startet den MailCatcher im Container neu, wenn er nicht mehr läuft (Testtag 15.12., Befund B4).
# Aufruf per crontab von claude_ai auf LD-DEV alle 5 Minuten.
docker inspect -f '{{.State.Running}}' shopware 2>/dev/null | grep -q true || exit 0
if ! docker exec shopware pgrep -f 'bin/mailcatcher' >/dev/null 2>&1; then
    docker exec -d shopware sudo /usr/bin/env mailcatcher --ip=0.0.0.0
    echo "$(date '+%F %T') MailCatcher neu gestartet" >> "$HOME/projekte/sw6-entwicklung-lohndruckerei/docker/backups/mailcatcher-waechter.log"
fi

# Crontab von www-data (Checkliste 1.9) wiederherstellen, wenn der Container neu angelegt wurde und wieder die
# Dockware-Vorgabe ohne MAILTO="" hat (sonst jede Minute eine Cron-Mail im MailCatcher; Testtag 20.12.).
if ! docker exec -u root shopware crontab -u www-data -l 2>/dev/null | grep -q '^MAILTO=""'; then
    docker exec -i -u root shopware crontab -u www-data - < "$(dirname "$0")/www-data.crontab"
    echo "$(date '+%F %T') Crontab www-data neu gesetzt" >> "$HOME/projekte/sw6-entwicklung-lohndruckerei/docker/backups/mailcatcher-waechter.log"
fi

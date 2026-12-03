#!/usr/bin/env bash
# Build-Rechte für alle eingebundenen Plugins einrichten (einmalig und nach neuen Plugins).
#
# Admin- und Storefront-Build laufen im Container als www-data und schreiben in die Build-Ordner ALLER Plugins
# (src/Resources/public, src/Resources/app/storefront/dist). Damit das ohne chmod/chown auf fremde Ordner geht:
#   - Gruppe GID 1000 (auf LD-DEV die Gruppe claude_ai, im Container „ldhost“, www-data ist Mitglied; legt docker/sw an)
#   - alles unter src/Resources gehört dieser Gruppe und ist gruppenschreibbar
#   - Ordner mit setgid, damit neue Dateien die Gruppe erben
#   - Builds laufen über docker/sw mit umask 002, claude_ai hat auf LD-DEV ohnehin umask 002
#
# Aufruf auf LD-DEV:  ~/projekte/sw6-entwicklung-lohndruckerei/docker/rechte.sh
# Ändert nur Gruppe und Rechte, keine Inhalte; Git merkt davon nichts.
set -euo pipefail
cd "$(dirname "$0")"
./sw -u root '
    for r in custom/plugins/Ld*/src/Resources; do
        [ -d "$r" ] || continue
        chgrp -R 1000 "$r"
        chmod -R g+rwX "$r"
        find "$r" -type d -exec chmod g+s {} +
        echo "ok  $r"
    done'

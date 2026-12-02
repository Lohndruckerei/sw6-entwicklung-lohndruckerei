# Lohndruckerei – Shopware-Entwicklungsumgebung mit Werkzeugen für die Druckdaten-Prüfung (Proba)
#
# Basis: lohndruckerei-sw6:2026-11-08 (lokal gespeicherter Stand von dockware/dev 6.7.2.2, Ubuntu 22.04).
# Dazu kommen die freien Werkzeuge, die Proba für die Tiefenprüfung nutzt (sw6-proba docs/PRUEFREGELN.md):
#   ghostscript  – Seiten rendern, Gesamtfarbauftrag (color.total_ink), Schriften, Transparenz
#   qpdf         – Struktur prüfen und reparieren
# pdfcpu ist optional und kommt später, falls gebraucht.
# Auf dem Produktivserver werden dieselben Pakete gebraucht.
#
# Bauen und starten (auf LD-DEV, in diesem Ordner):
#   docker compose build
#   docker compose up -d
# Shop und Datenbank liegen in den Volumes und bleiben beim Neuerstellen erhalten.

FROM lohndruckerei-sw6:2026-11-08

USER root
# Das PPA ondrej/php im Basis-Image hat seine Bezeichnung auf „(deprecated)“ geändert; ohne diese Erlaubnis
# bricht apt-get update ab. Erlaubt wird nur die geänderte Bezeichnung, nicht ein anderes Archiv.
RUN apt-get -o Acquire::AllowReleaseInfoChange::Label=true update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends ghostscript qpdf \
    && rm -rf /var/lib/apt/lists/* \
    && gs --version && qpdf --version | head -1

# wie im Basis-Image
USER dockware
WORKDIR /var/www/html

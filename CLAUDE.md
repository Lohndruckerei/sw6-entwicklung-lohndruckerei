# SW6 Entwicklung Lohndruckerei

Oberordner für alle echten Shopware-6-Plugins der Lohndruckerei und ihre gemeinsame Umgebung.
Gilt für jede Sitzung in diesem Ordner oder einem Unterordner. Projektspezifisches steht in der
CLAUDE.md des jeweiligen Plugins.

## Aufbau
| Ordner | Inhalt | GitHub |
|---|---|---|
| `sw6-mensura/` | Plugin LdMensura (Konfigurator, Kalkulation) | Lohndruckerei/sw6-mensura |
| `sw6-vectura/` | Plugin LdVectura (Versand, Verpackung) | Lohndruckerei/sw6-vectura |
| `sw6-lieferlotse/` | Plugin LdLieferLotse (Lieferanten) | Lohndruckerei/sw6-lieferlotse |
| `sw6-ordo/` | Plugin LdOrdo (Auftragsworkflow, Leitstand) | Lohndruckerei/sw6-ordo |
| `sw6-proba/` | Plugin LdProba (Druckdaten-Prüfung, Freigabe) | Lohndruckerei/sw6-proba |
| `sw6-opus/` | Plugin LdOpus (interne Produktion) | Lohndruckerei/sw6-opus |
| `sw6-partnerportal/` | Plugin LdPartnerportal (Portal für Geschäftskunden) | Lohndruckerei/sw6-partnerportal |
| `sw6-pecunia/` | Plugin LdPecunia (Zahlartzuschläge, Zahlungsbedingungen, Belege) | Lohndruckerei/sw6-pecunia |
| `sw6-theme/` | Plugin LdTheme (Storefront-Theme, Optik wie dev.lohndruckerei.eu) | Lohndruckerei/sw6-theme |
| `ld-admin-design/` | gemeinsames Admin-Design (Quelle, per `sync.sh` verteilt) | Lohndruckerei/sw6-backend-designsystem |
| `docker/` | `docker-compose.yml`, `sw` (Shopware-Befehle mit Sperre) und `backups/` (DB-Dumps, nicht versioniert) | dieses Repo |

Jedes Plugin ist ein eigenes Git-Repository und wird für sich versioniert, installiert und
aktualisiert. Dieses Oberverzeichnis versioniert nur CLAUDE.md, README.md und `docker/`.
Spielereien und Tests gehören nach `~/projekte/sw6-tests` (Repo Lohndruckerei/sw6-tests), nicht hierher.

## Ordner, Worktrees und Sitzungen (Schema, Pflicht)
Seit 2026-12-02 läuft alles nur auf der VM **LD-DEV** (Benutzer `claude_ai`). WSL und Docker Desktop auf dem
Windows-Rechner werden nicht mehr verwendet. Alle Projekte folgen demselben Schema:

```
~/projekte/
├── sw6-entwicklung-lohndruckerei/   Shopware 6: dieses Repo (CLAUDE.md, docker/, cockpit/) + Plugin-Repos
├── sw5-entwicklung/sw5-erechnung/   Shopware 5: Plugin E-Rechnung, Testsystem in testsystem/
├── amazon-versandhelfer/            Node-App Versandhelfer
└── _archiv/                         Altbestand, datiert (<was>-JJJJ-MM-TT); dort nicht arbeiten
```
Im Home-Ordner liegen keine Arbeitsordner, nur Konfiguration (`.claude`, `.ssh`, `ufw-setup.sh`).

Je Projekt (Plugin, App):
| Ebene | Ordner | Branch | Sitzung |
|---|---|---|---|
| Hauptordner | `<projekt>/` | `main` | **„<Projekt>-Entwicklung“** (Hauptsitzung): Doku, Version, Vertrag, Merges, Shop-Tests; vergibt den Hauptordner |
| Bereich | `<projekt>/.claude/worktrees/<bereich>` | `<bereich>/<thema>` | „<Projekt> <Bereich>“, unter der Hauptsitzung eingehängt |

- **Seitenleiste (seit 2026-12-08):** drei Abschnitte `SW6`, `SW5`, `Amazon`; darin nur die Hauptsitzungen
  (bei SW6 auch „Umgebung LD-DEV“). Nebensitzungen hängt die App unter die Sitzung, die sie gestartet hat; deshalb startet
  die Hauptsitzung ihre Bereichssitzungen selbst. Von Hand gestartete Sitzungen verschiebt Umgebung in den passenden Abschnitt.
- Bereiche heißen einheitlich `kern` (Datenmodell, Migrationen, Services, Store-/Admin-API, Events),
  `arbeitsplatz` (Administration) und `frontend` (Storefront bzw. Portal). Weitere Bereiche nur nach Rücksprache.
- Vertragsänderungen auf `contract/<thema>`, zuerst nach `main`. Keine Worktrees außerhalb von `.claude/worktrees/`.
- Worktrees bestehen dauerhaft; die Sitzung eines Bereichs wird erst gestartet, wenn dort gearbeitet wird.
- **Bereichssitzungen starten (seit 2026-12-06):** immer mit `cwd` = fester Worktree
  (`~/projekte/sw6-entwicklung-lohndruckerei/<plugin>/.claude/worktrees/<bereich>`) und `use_worktree: false`, nie mit einem
  neuen Worktree der App. Vor dem Start im Worktree den passenden Branch `<bereich>/<thema>` auschecken bzw. anlegen.
  Ein „Worktree folder“ in der SSH-Verbindung oder `worktree.location` in `~/.claude/settings.json` bleibt leer.
- Der Container lädt nur die Hauptordner. Getestet wird dort: Die Hauptsitzung vergibt den Ordner („Hauptordner
  belegt/frei“), getestet wird mit `git checkout --detach <commit>`, danach zurück auf `main`, `cache:clear`, leerer
  `git status`. Ein belegter Hauptordner wird von niemand anderem angefasst.
- Repo-Name auf GitHub = Ordnername (Lohndruckerei/<ordner>), Standard-Branch `main`.
- Übergreifendes (VM, Docker, Cockpit, Shopware-Updates, Umzüge) macht die Sitzung „Umgebung LD-DEV“ in diesem Ordner.

## Docker-Umgebung
- Läuft in der Ubuntu-VM **LD-DEV** (10.167.80.175) auf der Synology DS1618+; Zugriff per SSH als
  `claude_ai`. Die Firewall lässt nur 10.167.80.0/24 und 10.167.60.0/24 herein (`~/ufw-setup.sh`).
- Ein gemeinsamer Container `shopware` (Shopware 6.7, Dockware) für alle Plugins, definiert in
  `docker/docker-compose.yml` (Compose-Projekt `sw6-entwicklung-lohndruckerei`).
- Compose auf LD-DEV ausführen (`cd ~/projekte/sw6-entwicklung-lohndruckerei/docker && docker compose up -d`);
  die Plugin-Ordner sind relativ zur Compose-Datei eingebunden (`../sw6-…`).
- Shop und Datenbank liegen in den Volumes `sw6-entwicklung-lohndruckerei_shop` und `…_db` und überstehen
  ein Neuerstellen des Containers. Vor größeren Eingriffen DB-Dump nach `docker/backups/`.
- Neues Plugin: Ordner hier anlegen, Zeile unter `volumes` in der Compose-Datei ergänzen,
  `docker compose up -d`, dann `bin/console plugin:refresh`.
- **Schalter (true/false) immer mit `--json` setzen:** `docker/sw bin/console system:config:set <Schlüssel> false --json`. Ohne `--json` speichert Shopware den Text „false“, und der gilt als eingeschaltet (Pecunia, 20.12.). Danach mit `system:config:get` bzw. in `system_config` prüfen (`{"_value": false}`).
- Nach `plugin:update` mit neuer geplanter Aufgabe (Scheduled Task) zusätzlich `docker/sw bin/console scheduled-task:register`
  aufrufen und mit `scheduled-task:list` prüfen; das Update trägt neue Aufgaben nicht zuverlässig ein (Ordo, 13.12.).
- Shopware-Befehle **immer über `docker/sw`** (auf LD-DEV, Befehl läuft in `/var/www/html`):
  `~/projekte/sw6-entwicklung-lohndruckerei/docker/sw bin/console …`
- MySQL nur fürs Testsystem schneller (wart-30-4 a, seit 2026-12-07): `SET PERSIST` in `mysqld-auto.cnf` im Volume `_db`
  (übersteht Neuerstellen): `innodb_flush_log_at_trx_commit=2`, `sync_binlog=0`, Buffer Pool 512 MB, Slow-Log dauerhaft
  ab 2 s in `/var/lib/mysql/slow.log`. **Für den Live-Shop nie übernehmen.** Zurück: `RESET PERSIST` + Neustart. Dump davor:
  `backups/vor-mysql-tuning-2026-12-07-2323.sql.gz`.
- **Container braucht `cap_add: SYS_NICE` (seit 2026-12-17):** Ohne diese Berechtigung verweigert der Kernel 7.0.0-48 MySQL `mbind`. Der InnoDB-Start dauert dann über 30 s, das Dockware-Startskript bricht ab und der Container startet endlos neu. Wer die Compose-Datei ändert, lässt `cap_add` stehen. Sicherung von davor: `backups/db-volume-vor-recovery-2026-12-17.tar.gz`.
- **Schutz gegen die Startschleife (seit 2026-12-23):** `docker/mysql/init.d-mysql` ist ins Shop-Container eingebunden; MySQL darf beim Start 600 s statt 30 s brauchen (die NAS-Platte ist nach einem VM-Neustart langsam). Zusätzlich hält `docker/start-reihenfolge.sh` (Crontab `@reboot`) nach einem VM-Neustart den Stickerzauber-Container an, bis der LD-Shop antwortet, und startet ihn danach wieder; Protokoll in `docker/backups/start-reihenfolge.log`. Beides in der Compose-Datei bzw. Crontab stehen lassen.
- Shop-Mails: `MAILER_DSN=smtp://127.0.0.1:1025` in `/var/www/html/.env.local` (seit 2026-12-02, im Volume `_shop`);
  alle Mails landen im MailCatcher des Containers, Oberfläche unter http://ld-dev.lan:1080 (seit 2026-12-03).
- Shop: http://ld-dev.lan · Administration: http://ld-dev.lan/admin
- **Browser-Prüfung ohne den Benutzer (seit 2026-12-13, Benutzer-Entscheidung):** `docker/browser` startet ein unsichtbares
  Chromium (Image `ld-browser:1.49.1`, Bauanleitung `docker/browser.Dockerfile`) auf LD-DEV gegen `http://localhost`, meldet
  sich mit einem Test-Zugang an (admin aus `zugaenge.md`, sonst `-u <name>` = `backups/admin-test-<name>.local.txt` mit
  Zeilen „Benutzer:“/„Passwort:“) und gibt Seitentext und Konsolenfehler aus; `--shot NAME` legt ein Bild in `/tmp/ld-browser`,
  `--steps datei.py` (mit `def run(page): …`) spielt Klickfolgen. Beispiel: `docker/browser -u test-lv "#/ordo/start"`.
  Eine Prüfung gleichzeitig (Sperre), Container wird danach entfernt. **Admin-Prüfungen so machen, nicht mehr den Benutzer
  um eine Anmeldung in seinem Chrome bitten.** Passwörter nie in den Chrome des Benutzers eingeben; nur Testsystem.
  (unter Windows per `hosts`-Eintrag `10.167.80.175  ld-dev.lan`)

## Zugänge zum Testsystem LD-DEV
Sitzungen dürfen sich im Testsystem LD-DEV **ohne Rückfrage selbst anmelden** (Erlaubnis des Benutzers vom
2026-12-03). Das gilt nur für dieses Testsystem, nie für Live-Shops oder das Produktivsystem.
Die Zugangsdaten stehen nur lokal auf LD-DEV in `docker/zugaenge.md` (nicht versioniert, nie committen):

@docker/zugaenge.md

## Ein Container für alle: Sperre (Pflicht)
Alle Plugin-Sitzungen teilen sich den Container. Laufen `cache:clear`, `theme:compile`, `assets:install`,
`plugin:*`, `database:migrate` oder ein Build gleichzeitig, stoßen sie im Cache zusammen (Fehler im Cache-Ordner,
500er mit fremden Pfaden). Deshalb:
- Diese Befehle **nur über `docker/sw`** ausführen, nie direkt mit `docker exec`. Das Skript nimmt eine gemeinsame
  Sperre (`flock` auf `/tmp/lohndruckerei-shopware.lock` im Container); ein zweiter Aufruf wartet, bis der erste fertig
  ist (höchstens `SW_LOCK_WAIT` Sekunden, Vorgabe 1800, danach Abbruch mit Code 75).
- Mehrere Schritte, die zusammengehören, in **einem** Aufruf: `docker/sw "bin/console plugin:refresh && bin/console cache:clear"`.
- Als root: `docker/sw -u root <Befehl>`. Build-Ordner nie per chown/chmod umstellen, dafür gibt es `docker/rechte.sh`.
- Nur lesende Befehle (z. B. `bin/console system:config:get`, `mysql … SELECT`) und Shop-Testläufe brauchen die Sperre
  nicht. Wer einen Branch im Plugin-Ordner auscheckt, den der Container lädt, führt danach (und nach dem Zurückstellen)
  sofort `docker/sw bin/console cache:clear` aus.
- **Vor jedem `git checkout` im Hauptordner** (Branch-Wechsel, `--detach` zum Testen, Zurückstellen auf `main`) zuerst
  `docker/sw --status` aufrufen und nur bei „Sperre frei“ wechseln, danach sofort `docker/sw bin/console cache:clear`.
  Ist die Sperre belegt, warten und erneut prüfen: Sonst wartet das `cache:clear` minutenlang auf die Sperre, und so lange
  zeigt der Container auf fehlende Klassen (Runde 26, umg-26-1 a).

## Bauen im Container
- Die Docker-VM hat wenig Arbeitsspeicher; der volle Admin-Build läuft dann in den Speicher-Engpass.
  Plugins deshalb nur so bauen:
  `docker/sw "SHOPWARE_ADMIN_BUILD_ONLY_EXTENSIONS=1 bin/build-administration.sh && bin/console assets:install && bin/console cache:clear"`.
  Storefront entsprechend `docker/sw "bin/build-storefront.sh && bin/console cache:clear"`.
- **Rechte (seit 2026-12-03):** Der Build läuft als www-data und schreibt in die Build-Ordner **aller** Plugins.
  Dafür teilen sich `claude_ai` (LD-DEV) und www-data (Container) die Gruppe GID 1000 („ldhost“ im Container,
  legt `docker/sw` bei Bedarf an), `docker/sw` arbeitet mit `umask 002`, und alles unter `<plugin>/src/Resources`
  gehört Gruppe 1000, ist gruppenschreibbar und hat setgid-Ordner. So kann jede Sitzung jederzeit bauen und
  behält Git-Zugriff als `claude_ai`.
  - **Kein `chmod`/`chown` mehr** auf Build-Ordner, weder auf eigene noch auf fremde; keine Build-Dateien per `chown`
    „zurückgeben“.
  - Bei EACCES oder nach einem neuen Plugin einmal `docker/rechte.sh` ausführen (setzt Gruppe und Rechte, ändert keine
    Inhalte, Git merkt nichts). Builds immer über `docker/sw`, nie mit `docker exec` direkt (sonst fehlt `umask 002`).

## Ein Build baut alle Plugins (Pflicht)
Ein Admin-Build (auch mit `SHOPWARE_ADMIN_BUILD_ONLY_EXTENSIONS=1`) und ein Storefront-Build bauen **alle**
eingebundenen Plugins und schreiben in deren `src/Resources/public/administration` bzw. `src/Resources/app/storefront/dist`,
egal auf welchem Stand der Ordner des anderen Plugins gerade steht. Deshalb:
- Nach einem Build **nur die gebauten Dateien des eigenen Plugins committen**, fremde nie, auch nicht „zum Aufräumen“.
- Geänderte Build-Dateien in einem fremden Plugin-Ordner nicht anfassen. Die Sitzung, der der Ordner gehört,
  setzt sie zurück (`git checkout -- <pfad>`) oder baut auf ihrem Stand neu.
- Wer einen Plugin-Ordner für einen Test auf einem anderen Stand hat (z. B. losgelöster HEAD), prüft vor dem
  Zurückstellen mit `git status`, ob fremde Build-Dateien dazugekommen sind, und setzt genau diese Pfade zurück.
- Wer synchronisiert bzw. baut und dabei weiß, dass ein anderer Plugin-Ordner gerade für einen Test belegt ist,
  fragt vorher bei dessen Hauptsitzung an.

## Ressourcen schonen (Pflicht)
Die VM LD-DEV auf der NAS (Atom-CPU, begrenzter Speicher) teilt Speicher und CPU mit allen parallelen Sitzungen. Ziel ist, schneller
ans Ergebnis zu kommen, ohne Abstriche bei Qualität und Gründlichkeit – nur ohne Leerlauf und Überlast. Deshalb:
- Subagenten, Workflows und neue Sitzungen sind ohne Rückfrage erlaubt, aber maßvoll: höchstens zwei
  gleichzeitig, nacheinander statt breit aufgefächert; Kleines selbst erledigen. Suchen gezielt mit
  Grep/Glob und Teil-Lesen statt ganzer Ordner oder Dateien.
- Höchstens ein länger laufender Prozess je Sitzung (Build, Testlauf, Watcher, Dev-Server); keine Watcher
  oder `npm run watch`/`hot` dauerhaft laufen lassen, Hintergrundprozesse nach Gebrauch beenden.
- Builds und `cache:clear` nur, wenn für die Änderung nötig, und gebündelt in einem `docker/sw`-Aufruf am
  Ende statt nach jedem Schritt. Kein Neubau nur zum „Sicherheits-Check“.
- Tests gezielt (einzelne Datei/Filter) statt kompletter Suite; keine Warte- oder Abfrageschleifen.
- Browser-Prüfungen sparsam: Text lesen statt vieler Screenshots, Tabs danach schließen.
- Sparsam heißt nicht karg: Ergebnisse trotzdem verständlich und grafisch aufbereiten (Tabellen,
  Diagramme, Übersichten), wo das dem Verständnis hilft.

## Zusammenarbeit der Sitzungen (Pflicht, Benutzer 2026-12-07)
Die VM hat 4 Kerne und seit 2026-12-23 rund 7,4 GB (vorher 11 GB, vom Benutzer verkleinert); jede offene Claude-Sitzung belegt rund 200–300 MB, auch wenn sie nichts tut.
Am 2026-12-07 liefen 44 Sitzungsprozesse mit zusammen fast 10 GB, die VM stockte. Damit sich die Plugins nicht
gegenseitig ausbremsen:
- **Ampel vor jedem Start:** Vor einer neuen Bereichssitzung, einem Build, einem Shop-Testlauf oder einem Test im
  Hauptordner `docker/sw --status` aufrufen. Es zeigt Auslastung (grün/gelb/rot), belegte Hauptordner und die Sperre.
  **Rot:** nichts Neues starten, erst die laufende Arbeit beenden. **Gelb:** nur Nötiges, Builds bündeln.
- **Je Plugin höchstens zwei gleichzeitig arbeitende Sitzungen** (Hauptsitzung mitgezählt). Weitere Bereiche
  nacheinander, nicht parallel; was nicht eilt, wartet auf den nächsten freien Platz.
- **Builds bündeln:** Ein Build baut alle Plugins. Wer bauen will und sieht, dass die Sperre gerade ein Build hält,
  wartet ihn ab, statt einen zweiten einzureihen, und baut danach einmal für alle eigenen Änderungen.
- **Hauptordner kurz belegen:** Test im Hauptordner (losgelöster Stand) zügig durchziehen und sofort auf `main`
  zurückstellen; `--status` zeigt jedem, welcher Hauptordner gerade belegt ist. Ein belegter Ordner wird nicht angefasst.
- **Keine Doppelarbeit:** Wer eine Schnittstelle eines anderen Plugins braucht, fragt dessen Hauptsitzung statt sie
  selbst nachzubauen; Vertragsänderungen laufen über `contract/…` zuerst nach `main`.
- **Fertige Sitzungen schließen:** Eine Bereichssitzung, deren Arbeit gemergt ist und deren Worktree sauber ist,
  nicht offen herumstehen lassen; die Hauptsitzung meldet sie dem Benutzer zum Archivieren (Worktree bleibt).

## Wochenkontingent schonen (Pflicht, Benutzer 2026-12-08)
Alle Sitzungen teilen sich ein Wochenkontingent. Jeder Durchlauf einer Sitzung liest ihren ganzen Verlauf neu; lange
Sitzungen, die oft geweckt werden, verbrauchen am meisten. Ziel: gleiche Qualität, weniger Leerlauf. Deshalb:
- **Nachrichten an andere Sitzungen sparsam:** Jede Nachricht weckt die Empfängerin für einen ganzen Durchlauf.
  Nur schreiben, wenn die Empfängerin etwas tun oder wissen muss, mehrere Punkte in **einer** Nachricht. Erhaltene
  Infos nicht quittieren, keine „Danke/verstanden“-Antworten, keine Rundschreiben an alle (Regeln für alle stehen hier).
- **Fragen nicht abfragen lassen:** Nicht eilige Fragen trägt jede Sitzung selbst in ihre Datei
  `fragenkatalog/<Plugin>-Entwicklung.md` ein (Abschnitt „Offene Fragen“). Der Fragebogen liest die Dateien, statt alle
  Sitzungen anzuschreiben, und schreibt beim Verteilen nur die Sitzungen an, die eine Antwort bekommen.
- **Passendes Modell:** Subagenten für Suchen, Lesen, Prüfläufe und Zusammenfassen mit `model: "sonnet"` (einfaches
  Suchen `haiku`). Opus nur für Entwurf, Code mit Tragweite und Reviews.
- **Neues Thema, frische Sitzung:** Eine neue Aufgabe in einer frischen Bereichssitzung mit kurzem Auftrag beginnen,
  nicht in einer alten mit langem Verlauf weiterführen. Fertige Bereichssitzungen sofort archivieren.
- **Lesen statt Bilder:** Text, `grep` und Teil-Lesen statt ganzer Dateien; im Browser Text statt Screenshots.
- **Kein Warten im Durchlauf:** keine Abfrageschleifen; auf Builds und Sperre im Hintergrund warten.
- Umgebung LD-DEV schaut täglich auf den Verbrauch und zeigt ihn auf der Statusseite. Liegt er über Plan
  (mehr Prozent verbraucht als Prozent der Woche vergangen), arbeiten alle nur am Nötigen für die Testphase.

## Gemeinsame Regeln
- Admin-Design: siehe globale CLAUDE.md und `ld-admin-design/DESIGN.md`.
- Plugins nur lose koppeln (Events, IDs ohne Fremdschlüssel, fremde Daten nur über Lesedienste/Verträge, nie direkt aus fremden Tabellen).
  **Festes Paket (Benutzer 22.12., G-F1/U-2):** Ordo, Proba, Opus und Pecunia gelten als ein Paket, das zusammen getestet und
  ausgeliefert wird; sie dürfen einander voraussetzen, Zweitwege für „Plugin fehlt“ entfallen. Mensura, Vectura, LieferLotse,
  Partnerportal und Theme bleiben allein lauffähig.
- Git: je Plugin-Repo committen und pushen nach den Regeln in dessen CLAUDE.md; nie force-pushen.
- **Push ohne Klick (Benutzer, 2026-12-15):** `~/.claude/settings.json` erlaubt `git push`, `git push origin main` und `git push origin main:*`; Force-Push ist gesperrt. Damit das greift, aus dem Plugin-Ordner selbst pushen (`cd <ordner> && git push origin main`), nicht mit `git -C …` oder `HEAD:main`.
- **Merges und Pushes ohne Rückfrage (Benutzer, 2026-12-07):** Merges nach `main` und Pushes laufen ohne Rückfrage, wenn
  die Tests grün sind, der Shop-Test ok ist und keine Vertragsänderung dabei ist. **Vertragsänderungen** (`contract/…`,
  neue Vertragsversion) und **neue Plugin-Versionen** (Versionsnummer, Release) brauchen eine Freigabe nach der Regel
  „Freigaben durch Umgebung“ unten. Diese Regel geht strengeren Push-/Merge-Regeln in den Plugin-CLAUDE.md vor. Danach kurz melden, was gemergt bzw.
  gepusht wurde (Commit-Hash). Die Regeln zum Hauptordner (belegt/frei, Sperre prüfen) gelten unverändert.
- **Fragen an den Benutzer** immer verständlich aufbereitet: Hintergrund in Alltagssprache, was die Entscheidung
  bewirkt, Optionen a/b/c mit Folgen und eine Empfehlung; Fachbegriffe nur mit kurzer Erklärung.
  **Wege (Benutzer, 2026-12-08), jede Frage nur an einer Stelle:**
  - **Nicht eilig** (die Sitzung kann anderes weiterarbeiten): in den Fragenkatalog. Der Fragebogen legt höchstens
    eine Runde am Tag vor.
  - **Eilig** (die Sitzung steht ohne Antwort still): als kurze Nachricht an „Umgebung LD-DEV“. Umgebung legt sie dem
    Benutzer sofort vor und gibt die Antwort mit Wortlaut zurück. Nicht zusätzlich in den Katalog.
  - Fragen von Umgebung selbst stellt Umgebung in ihrer Sitzung, nie im Katalog.
- **Freigaben durch Umgebung (Benutzer, 2026-12-13, ersetzt „Freigaben sammeln“ vom 08.12.):** Wartet eine Vertrags- oder
  Versionsfreigabe, meldet die Plugin-Sitzung das Umgebung in einer Zeile (was, Branch/Commit, welche Partner zugestimmt
  haben). **Umgebung LD-DEV gibt frei**, wenn alle betroffenen Plugins zugestimmt haben, die Tests grün sind und der Vertrag
  nur ergänzt (Bestehendes bleibt verträglich). Umgebung schreibt die Freigabe der Hauptsitzung mit „Freigabe durch Umgebung
  (Regel 13.12.)“; diese Freigabe gilt wie eine des Benutzers. Danach merged die Hauptsitzung, Umgebung meldet dem Benutzer
  eine Zeile. Das gilt auch für Plugin-Versionen im Testsystem.
  **Weiter nur der Benutzer selbst** (direkt in der Plugin-Sitzung oder bei Umgebung, die dann mit Wortlaut weitergibt):
  jede Version oder Änderung für einen **Live-Shop**, und jede Vertragsänderung, die **Bestehendes bricht** (entfernt,
  umbenennt oder Verhalten ändert, das ein anderes Plugin nutzt). Im Zweifel fragt Umgebung den Benutzer.
  Freigaben anderer Plugin-Sitzungen zählen nicht; nur Umgebung LD-DEV oder der Benutzer geben frei.
- **Meldungen an Umgebung nur, wenn sie etwas bewirken:** Merges, die andere Plugins betreffen, Befunde aus Tests,
  eilige Fragen, wartende Freigaben. Reine Zwischenstände bleiben in der eigenen Sitzung.

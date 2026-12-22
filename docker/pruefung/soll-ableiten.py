#!/usr/bin/env python3
"""Leitet das erste Soll für den Rollentest aus dem heutigen Stand ab (Datenbank von LD-DEV, nur lesend).

Aufruf:  python3 -I docker/pruefung/soll-ableiten.py            schreibt docker/pruefung/rollen-soll.json
Quellen: ld_ordo_station, ld_ordo_workspace(_station/_role), acl_role, user (test-*), plus Befunde aus
fragenkatalog/status/VOLLTEST-2-ADMIN.md (nur als Markierung „prüfen“, nie als Soll).
Danach von Hand nachziehen: Das Soll ist die Datei rollen-soll.json, nicht dieses Skript.
"""
import json
import subprocess
from pathlib import Path

HIER = Path(__file__).resolve().parent
# Arbeitsplätze in der Leiste (Beschriftung) -> Ordo-Arbeitsplätze, aus deren Rechten sie folgen (Stand 22.12.: „Layout-Umstellung“)
LEISTE_ZU_ARBEITSPLATZ = {'Ordo-Arbeitsplatz': ['Kundenservice', 'Chef'], 'Datenprüfung': ['Datenprüfung'], 'Opus · Produktion': ['Produktion'],
                          'Versand': ['Logistik'], 'Buchhaltung': ['Buchhaltung']}
LOGIN_ROLLEN = ['test-hs', 'test-sp', 'test-lv', 'test-gb', 'test-dp', 'test-ch', 'admin']


def sql(q: str) -> list[list[str]]:
    out = subprocess.run(['docker', 'exec', 'shopware', 'mysql', '-uroot', '-proot', 'shopware', '--default-character-set=utf8mb4',
                          '-N', '-B', '-e', q], capture_output=True, text=True, check=True).stdout
    return [l.split('\t') for l in out.splitlines() if l]


def main() -> None:
    ws = sql("select hex(id), name from ld_ordo_workspace where active=1 order by position")
    stationen = {}   # name -> {typ, plugin, arbeitsplaetze:{ap: modus-je-rolle}}
    ap_stationen = {}
    for wid, wname in ws:
        rows = sql(f"select s.name, s.plugin, s.hidden, s.active from ld_ordo_workspace_station x join ld_ordo_station s on s.id=x.station_id "
                   f"where x.workspace_id=unhex('{wid}') order by x.position")
        ap_stationen[wname] = [r[0] for r in rows if r[2] == '0' and r[3] == '1']
        for r in rows:
            stationen.setdefault(r[0], {'plugin': r[1], 'arbeitsplaetze': []})['arbeitsplaetze'].append(wname)
    # Modus je Arbeitsplatz und acl-Rolle
    modus = {}
    for wname, rname, mode in sql("select w.name, r.name, wr.mode from ld_ordo_workspace_role wr join ld_ordo_workspace w on w.id=wr.workspace_id "
                                  "join acl_role r on r.id=wr.acl_role_id"):
        modus.setdefault(rname, {})[wname] = mode
    logins = {}
    for user, rollen in sql("select u.username, ifnull(group_concat(r.name separator '|'),'') from user u left join acl_user_role ur on ur.user_id=u.id "
                            "left join acl_role r on r.id=ur.acl_role_id where u.username like 'test-%' or u.username='admin' group by u.id"):
        logins[user] = [x for x in rollen.split('|') if x]

    # Stationen, bei denen das Soll nicht nur aus der Arbeitsplatz-Tabelle folgt (Zusatzrechte, Mehrfachzuordnung, bekannte Befunde)
    zusatz = {'Nachweise bestätigen': 'hängt an Zusatzrolle „Freigabe auf Nachweis“ bzw. Fachrecht (A-16)',
              'Übergabekorb': 'Fachrecht Buchhaltung (A-16)', 'DATEV-Export': 'Fachrecht Buchhaltung',
              'Statistik': 'Fachrecht Chef', 'Weg verlassen': 'Fachrecht Chef', 'Aufgaben': 'in zwei Arbeitsplätzen (Kundenservice, Chef)',
              'Wareneingang': 'in zwei Arbeitsplätzen (Kundenservice, Logistik)'}
    pruefen_paare = {('test-ch', 'Produktion'): 'A-9: „Mein Arbeitsplatz Produktion“, aber nur ansehen',
                     ('test-hs', 'Versandvorbereitung'): 'A-5: zeigte still die Liste „Auftragsannahme“'}

    soll = {}
    for login in LOGIN_ROLLEN:
        eff = {}   # Arbeitsplatz -> edit|view
        if login == 'admin':
            eff = {w: 'edit' for _, w in ws}
        else:
            for r in logins.get(login, []):
                for w, m in modus.get(r, {}).items():
                    if eff.get(w) != 'edit':
                        eff[w] = m
        eintraege = {}
        for st, info in stationen.items():
            if st not in {s for lst in ap_stationen.values() for s in lst}:
                continue
            modi = [eff.get(a) for a in info['arbeitsplaetze']]
            erwartet = 'bearbeiten' if 'edit' in modi else ('ansehen' if 'view' in modi else 'nicht da')
            hinweise = []
            if st in zusatz and login != 'admin':
                hinweise.append(zusatz[st])
            for (lg, ap), t in pruefen_paare.items():
                if lg == login and (ap in info['arbeitsplaetze'] or ap == st):
                    hinweise.append(t)
            if len(set(modi)) > 1:
                hinweise.append('Arbeitsplätze widersprechen sich: ' + ', '.join(f'{a}={m}' for a, m in zip(info['arbeitsplaetze'], modi)))
            eintraege[st] = {'erwartet': erwartet, 'arbeitsplaetze': info['arbeitsplaetze']}
            if hinweise:
                eintraege[st]['pruefen'] = '; '.join(hinweise)
        leiste = {}
        for lw, aps in LEISTE_ZU_ARBEITSPLATZ.items():
            modi = [eff.get(a) for a in aps]
            leiste[lw] = {'erwartet': 'bearbeiten' if 'edit' in modi else ('ansehen' if 'view' in modi else 'nicht da'), 'gruppe': 'Mein Arbeitsplatz' if 'edit' in modi else 'Andere ansehen'}
            if login != 'admin' and len(aps) > 1:
                leiste[lw]['pruefen'] = 'Zuordnung Leiste ↔ Ordo-Arbeitsplatz (' + ' + '.join(aps) + ') aus dem heutigen Aussehen geschlossen'
            if lw == 'Opus · Produktion' and login != 'admin':
                leiste[lw]['pruefen'] = 'Zuordnung Leiste ↔ Ordo-Arbeitsplatz Produktion aus dem heutigen Aussehen geschlossen'
        leiste_ordo = {w: {'erwartet': 'bearbeiten' if eff.get(w) == 'edit' else ('ansehen' if eff.get(w) == 'view' else 'nicht da'),
                           'gruppe': 'Mein Arbeitsplatz' if eff.get(w) == 'edit' else 'Andere ansehen'} for _, w in ws}
        soll[login] = {'leiste': leiste, 'leiste_ordo': leiste_ordo, 'rollen': logins.get(login, []), 'arbeitsplatz': {w: m for w, m in eff.items()}, 'stationen': eintraege}

    seiten = [
        {'name': 'Ordo-Einrichtung', 'hash': '#/ordo-einrichtung/rollen', 'erwartet': {l: ('bearbeiten' if l == 'admin' else 'nicht da') for l in LOGIN_ROLLEN},
         'pruefen': {'test-ch': 'A-10: Zugriff verweigert statt eigener Satz'}},
        {'name': 'Vectura-Überblick', 'hash': '#/ld/vectura/overview', 'erwartet': {l: ('bearbeiten' if l == 'admin' else 'nicht da') for l in LOGIN_ROLLEN},
         'pruefen': {l: 'Fachrecht je Plugin noch im Umbau' for l in LOGIN_ROLLEN if l != 'admin'}},
        {'name': 'Mensura-Überblick', 'hash': '#/ld/mensura/overview', 'erwartet': {l: ('bearbeiten' if l in ('admin',) else 'nicht da') for l in LOGIN_ROLLEN},
         'pruefen': {l: 'Chef/Service haben Mensura-Rollen; Soll unsicher' for l in ('test-ch', 'test-hs')}},
        {'name': 'Pecunia-Zuschläge', 'hash': '#/ld/pecunia/surcharge', 'erwartet': {l: ('bearbeiten' if l == 'admin' else 'nicht da') for l in LOGIN_ROLLEN},
         'pruefen': {l: 'Buchhaltung/Chef: Fachrecht unklar' for l in ('test-gb', 'test-ch')}},
        {'name': 'Proba-Prüfprofile', 'hash': '#/ld/proba/check-profiles', 'erwartet': {l: ('bearbeiten' if l == 'admin' else 'nicht da') for l in LOGIN_ROLLEN},
         'pruefen': {'test-dp': 'Datenprüfung: vermutlich ansehen oder bearbeiten, unklar'}},
        {'name': 'Opus-Einrichtung', 'hash': '#/opus/einrichtung', 'erwartet': {l: ('bearbeiten' if l == 'admin' else 'nicht da') for l in LOGIN_ROLLEN},
         'pruefen': {'test-sp': 'Produktion: vermutlich ansehen, unklar'}},
    ]
    out = {'hinweis': 'Erstes Soll, abgeleitet am 22.12.2026 aus ld_ordo_workspace_role/_station und acl_role (soll-ableiten.py). '
                      'Werte: bearbeiten | ansehen | nicht da. Einträge mit „pruefen“ sind unsicher; Abweichungen dort zuerst klären. '
                      '„leiste“ = Beschriftung der Plugin-Arbeitsplätze (Ordo-Arbeitsplatz, Datenprüfung, Versand …), „leiste_ordo“ = Beschriftung nach Ordo-Arbeitsplätzen (Kundenservice, Produktion …); der Test nimmt die Fassung, die zur Leiste passt (die Plugins stellen gerade um). Von Hand anpassen, sobald die Plugins Rechte/Menü/Stationen umgebaut haben.',
           'start': '#/ordo/start', 'logins': LOGIN_ROLLEN, 'rollen': soll, 'seiten': seiten}
    (HIER / 'rollen-soll.json').write_text(json.dumps(out, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    n = sum(len(v['stationen']) for v in soll.values())
    p = sum(1 for v in soll.values() for s in v['stationen'].values() if 'pruefen' in s)
    print(f'rollen-soll.json geschrieben: {len(soll)} Logins, {n} Einträge, davon {p} mit „prüfen“')


if __name__ == '__main__':
    main()

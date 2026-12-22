#!/usr/bin/env python3
"""Rollentest für die Administration von LD-DEV (nur Testsystem, nur lesend).

Meldet sich mit docker/browser nacheinander als test-hs, test-sp, test-lv, test-gb, test-dp, test-ch und admin an,
liest Leiste und Stationen, ruft jede Station/Seite aus rollen-soll.json auf und vergleicht mit dem Soll
(bearbeiten | ansehen | nicht da). Gemeldet werden außerdem Konsolenfehler, die Shopware-Seite „Zugriff verweigert“,
leere Karten/Seiten und stille Umleitungen. Ausgabe: Tabelle „Station × Rolle“, danach die Abweichungen.
Exit-Code 0 = alles wie im Soll, 1 = Abweichung, 2 = Lauf nicht möglich (z. B. Anmeldung).

Aufruf (über docker/pruefung/rollentest):  rollentest [--nur test-hs,test-lv] [--soll DATEI] [--ohne-bericht]
Das Soll steht NUR in rollen-soll.json (erste Fassung: soll-ableiten.py), nicht im Code.
"""
import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
from datetime import datetime
from pathlib import Path

HIER = Path(__file__).resolve().parent
BROWSER = HIER.parent / 'browser'
KURZ = {'bearbeiten': 'b', 'ansehen': 'a', 'nicht da': '–'}


def lauf(login: str, soll: dict, seiten_nur_admin: bool) -> dict | None:
    tmp = Path(tempfile.mkdtemp(prefix=f'rollentest-{login}-'))
    (tmp / 'out').mkdir()
    shutil.copy(HIER / 'rollentest-schritte.py', tmp / 'schritte.py')
    job = {'user': login, 'start': soll['start'], 'stationen': list(soll['rollen'][login]['stationen']),
           'seiten': [{'name': s['name'], 'hash': s['hash']} for s in soll['seiten']]}
    (tmp / 'job.json').write_text(json.dumps(job, ensure_ascii=False), encoding='utf-8')
    env = dict(os.environ, SW_BROWSER_OUT=str(tmp / 'out'))
    t0 = time.time()
    p = subprocess.run([str(BROWSER), '-u', login, '--steps', str(tmp / 'schritte.py'), '--max', '200', soll['start']],
                       env=env, capture_output=True, text=True)
    erg = tmp / 'out' / 'rollentest.json'
    if p.returncode != 0 or not erg.exists():
        print(f'  {login}: Lauf fehlgeschlagen (Code {p.returncode}): ' + (p.stderr or p.stdout).strip().splitlines()[-1][:200] if (p.stderr or p.stdout).strip() else f'  {login}: Lauf fehlgeschlagen', file=sys.stderr)
        shutil.rmtree(tmp, ignore_errors=True)
        return None
    daten = json.loads(erg.read_text(encoding='utf-8'))
    daten['sekunden'] = round(time.time() - t0)
    roh = HIER / 'ergebnis' / 'roh'
    roh.mkdir(parents=True, exist_ok=True)
    (roh / f"rollentest-{login}-{datetime.now():%Y-%m-%d-%H%M}.json").write_text(json.dumps(daten, ensure_ascii=False, indent=1), encoding='utf-8')
    shutil.rmtree(tmp, ignore_errors=True)
    return daten


def einr_soll(soll: dict, login: str, eintrag: str) -> str:
    """Soll für einen Eintrag der Leistengruppe „Einrichtung“ (Admin-Design 7.48); Vorgabe, dann je Login, dann je Login und Eintrag."""
    e = soll.get('einrichtung', {})
    return e.get('je_login', {}).get(login, {}).get(eintrag) or e.get('je_login', {}).get(login, {}).get('*') or e.get('standard', 'ansehen')


def bewerten(login: str, soll: dict, daten: dict) -> dict:
    """Je Eintrag: {ok, text, pruefen, ...}; ok=None heißt „nicht prüfbar“."""
    res = {}
    leiste = soll['rollen'][login].get('leiste', {})
    sicht = set(daten.get('leiste_arbeitsplaetze', []))
    if len(sicht & set(soll['rollen'][login].get('leiste_ordo', {}))) > len(sicht & set(leiste)):
        leiste = soll['rollen'][login]['leiste_ordo']   # Leiste zeigt Ordo-Arbeitsplätze statt Plugin-Arbeitsplätze
    gesehen = set()
    gesehen_einr = set()
    for r in daten['ergebnisse']:
        probleme = list(r.get('probleme', []))
        ist = r['zustand']
        if r['art'] == 'leiste':
            name = 'Arbeitsplatz: ' + r['name']
            gesehen.add(r['name'])
            e = leiste.get(r['name'], {'erwartet': 'nicht da', 'gruppe': ''})
            erwartet, pruefen = e['erwartet'], e.get('pruefen')
            gruppe = (r.get('gruppe') or '').strip().lower()
            if e.get('gruppe') and gruppe and gruppe not in (e['gruppe'].lower(), 'einrichtung'):
                probleme.append(f"Leiste: Gruppe „{r['gruppe']}“ statt „{e['gruppe']}“")
        elif r['art'] == 'einrichtung':
            name = 'Einrichtung: ' + r['name']
            gesehen_einr.add(r['name'])
            erwartet, pruefen = einr_soll(soll, login, r['name']), None
            if (r.get('gruppe') or '').strip().lower() != 'einrichtung':
                probleme.append('nicht in der Gruppe „Einrichtung“')
        elif r['art'] == 'station':
            name = r['name']
            e = soll['rollen'][login]['stationen'][name]
            erwartet, pruefen = e['erwartet'], e.get('pruefen')
            if r.get('ohne_stationen'):
                res[name] = {'ok': None, 'text': 'nicht prüfbar (Leiste liefert keine Stationen)', 'pruefen': pruefen, 'ist': 'n/p', 'erwartet': erwartet,
                             'art': 'station', 'konsole': [], 'http': []}
                continue
            if not r.get('in_leiste') and erwartet != 'nicht da' and not e.get('nur_mit_inhalt'):
                probleme.append('fehlt in der Leiste')
            if not r.get('in_leiste') and e.get('nur_mit_inhalt'):
                probleme = []   # Station „ausblenden, wenn leer“ (hide_when_empty): fehlen ist richtig
                erwartet = 'nicht da'
            if ist == 'nicht da' and not r.get('in_leiste') and erwartet == 'nicht da':
                probleme = []   # richtig: nicht in der Leiste
        else:
            name = r['name']
            s_ = next(x for x in soll['seiten'] if x['name'] == name)
            erwartet, pruefen = s_['erwartet'].get(login, 'nicht da'), s_.get('pruefen', {}).get(login)
        if ist == 'bearbeiten' and erwartet == 'ansehen':
            probleme.append('keine Hinweiszeile „nur ansehen“' + (', aktive Knöpfe: ' + ', '.join(r['knoepfe']) if r.get('knoepfe') else ', keine aktiven Hauptknöpfe'))
        ok = (ist == erwartet) and not probleme
        text = '' if ok else f'soll {erwartet}, ist {ist}' + (' – ' + '; '.join(probleme) if probleme else '')
        res[name] = {'ok': ok, 'text': text, 'pruefen': pruefen, 'ist': ist, 'erwartet': erwartet, 'art': r['art'],
                     'konsole': r.get('konsole', []), 'http': r.get('http', [])}
    for lw in soll.get('einrichtung', {}).get('eintraege', []):
        if lw not in gesehen_einr:
            erw = einr_soll(soll, login, lw)
            res['Einrichtung: ' + lw] = {'ok': False, 'text': f'soll {erw}, ist nicht da – fehlt in der Gruppe „Einrichtung“', 'pruefen': None, 'ist': 'nicht da',
                                         'erwartet': erw, 'art': 'einrichtung', 'konsole': [], 'http': []}
    for lw, e in leiste.items():
        if lw not in gesehen and e['erwartet'] != 'nicht da':
            res['Arbeitsplatz: ' + lw] = {'ok': False, 'text': f"soll {e['erwartet']}, ist nicht da – fehlt in der Leiste", 'pruefen': e.get('pruefen'), 'ist': 'nicht da',
                                          'erwartet': e['erwartet'], 'art': 'leiste', 'konsole': [], 'http': []}
    return res


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument('--nur', help='kommagetrennte Logins, Vorgabe alle aus der Soll-Datei')
    ap.add_argument('--soll', default=str(HIER / 'rollen-soll.json'))
    ap.add_argument('--ohne-bericht', action='store_true', help='keine Datei in docker/pruefung/ergebnis schreiben')
    a = ap.parse_args()
    soll = json.loads(Path(a.soll).read_text(encoding='utf-8'))
    logins = a.nur.split(',') if a.nur else soll['logins']
    alle: dict[str, dict] = {}
    nicht_gelaufen = []
    for lg in logins:
        print(f'== {lg} …', flush=True)
        d = lauf(lg, soll, False)
        if d is None:
            nicht_gelaufen.append(lg)
            continue
        alle[lg] = bewerten(lg, soll, d)
        print(f'   {len(d["ergebnisse"])} Seiten in {d["sekunden"]} s, Leiste: {", ".join(d["leiste_arbeitsplaetze"]) or "(leer)"}', flush=True)
    if not alle:
        print('Kein Lauf möglich.', file=sys.stderr)
        return 2

    namen: list[str] = []
    for lg in alle:
        for n in alle[lg]:
            if n not in namen:
                namen.append(n)
    zeilen = ['## Tabelle Station × Rolle', '', 'Zelle: `ok b|a|–` = wie im Soll (bearbeiten, ansehen, nicht da), `ABW` = Abweichung, `n/p` = nicht prüfbar, `?` = Soll unsicher („prüfen“).', '',
              '| Station / Seite | ' + ' | '.join(alle) + ' |', '|---|' + '---|' * len(alle)]
    abw: list[str] = []
    nicht_pruefbar: dict[str, int] = {}
    zahl = {'ok': 0, 'abw': 0, 'pruefen_abw': 0}
    for n in namen:
        zellen = []
        for lg in alle:
            e = alle[lg].get(n)
            if e is None:
                zellen.append('')
                continue
            q = '?' if e['pruefen'] else ''
            if e['ok'] is None:
                zellen.append('n/p'); nicht_pruefbar.setdefault(lg, 0); nicht_pruefbar[lg] += 1
            elif e['ok']:
                zellen.append(f"ok {KURZ[e['erwartet']]}{q}"); zahl['ok'] += 1
            else:
                zellen.append(f'**ABW**{q}'); zahl['abw'] += 1
                zahl['pruefen_abw'] += 1 if e['pruefen'] else 0
                abw.append(f"- {lg} × {n}: {e['text']}" + (f"  (prüfen: {e['pruefen']})" if e['pruefen'] else ''))
        zeilen.append(f'| {n} | ' + ' | '.join(zellen) + ' |')
    for lg, n in nicht_pruefbar.items():
        abw.append(f'- {lg}: Leiste liefert keine Stationen – {n} Stationen nicht prüfbar (n/p). Ursache siehe Konsolenfehler/HTTP-Meldungen')
        zahl['abw'] += 1
    zeilen += ['', '## Abweichungen', ''] + (abw or ['keine'])
    kons: dict[str, set] = {}
    for lg in alle:
        for n, e in alle[lg].items():
            for k in e['konsole'] + e.get('http', []):
                kons.setdefault(k[:200], set()).add(lg)
    if kons:
        zeilen += ['', '## Konsolenfehler und HTTP-Fehler (je Text, Rollen)', ''] + [f"- {k} ({', '.join(sorted(v))})" for k, v in kons.items()]
    if nicht_gelaufen:
        zeilen += ['', '## Nicht gelaufen', ''] + [f'- {x}' for x in nicht_gelaufen]
    zeilen += ['', f"Zusammenfassung: {zahl['ok']} ok, {zahl['abw']} Abweichungen (davon {zahl['pruefen_abw']} bei unsicherem Soll), {len(nicht_gelaufen)} Logins nicht gelaufen."]
    bericht = '\n'.join(zeilen)
    print('\n' + bericht)
    if not a.ohne_bericht:
        ziel = HIER / 'ergebnis'
        ziel.mkdir(exist_ok=True)
        f = ziel / f"rollentest-{datetime.now():%Y-%m-%d-%H%M}.md"
        f.write_text(f'# Rollentest {datetime.now():%d.%m.%Y %H:%M}\n\n' + bericht + '\n', encoding='utf-8')
        print(f'\nBericht: {f}')
    return 1 if (zahl['abw'] or nicht_gelaufen) else 0


if __name__ == '__main__':
    sys.exit(main())

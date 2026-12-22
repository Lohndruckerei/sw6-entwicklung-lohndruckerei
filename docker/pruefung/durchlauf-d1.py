#!/usr/bin/env python3
"""Automatischer Durchlauf D1 auf LD-DEV: Bestellung bis Versand und Rechnung (nur Testsystem, nie Live).

Ablauf (je Schritt: Aktion, dann Stand prüfen, dann Mails im MailCatcher):
  1 Bestellung  Standardkunde umgebung-standard@ld-dev.lan, SW10001 (INTERN), Vorkasse, Druckdaten (Store-API, testbestellung/bestellen.py, Rolle N)
  2 Zahlung     Zahlungseingang buchen (Pecunia-Admin-API)
  3 Proba       Checkliste abhaken, freigeben, übergeben (Proba-Admin-API)
  4 Produktion  Opus-Arbeitsgänge starten und beenden (Opus-Admin-API)
  5 Versand     Paketschein über die Sandbox (Vectura-Admin-API) -> Sendung, Versandstatus
  6 Rechnung    Beleg/Rechnung von Pecunia, Endstand in Ordo
Geprüft werden Ordo-Positionsstatus, Proba-Akte, Opus-Auftrag, Vectura-Sendung, Beleg und die Mails des Kunden
(MailCatcher localhost:1080; es dürfen nur erwartete Mails kommen). Die Datenbank wird nur gelesen.
Alles Angelegte steht in docker/pruefung/ergebnis/d1-testdaten-<zeit>.txt/.json (Bestell-IDs wie in docker/bereinigen).

Aufruf (über docker/pruefung/durchlauf-d1):
  durchlauf-d1                       legt EINE neue Bestellung an und spielt alles durch
  durchlauf-d1 --bestellung 10003    setzt eine vorhandene Bestellung fort (keine neue Bestellung)
  durchlauf-d1 --trocken             nur prüfen, ob die Bestellung möglich wäre (nichts wird angelegt)
Exit-Code 0 = alle Schritte wie erwartet, 1 = Abweichung, 2 = Lauf nicht möglich.
"""
import argparse
import contextlib
import io
import json
import re
import subprocess
import sys
import time
import urllib.request
from datetime import datetime
from pathlib import Path

HIER = Path(__file__).resolve().parent
sys.path.insert(0, str(HIER.parent / 'testbestellung'))

KUNDE = 'umgebung-standard@ld-dev.lan'
ROLLE = 'N'            # testbestellung/bestellen.py: Standardkunde, SW10001, INTERN, Vorkasse
MAILCATCHER = 'http://localhost:1080'
WARTEN = 180           # Sekunden je Prüfung (asynchrone Aufgaben laufen im Container höchstens einmal je Minute)

ergebnisse: list[dict] = []
testdaten: dict = {'angelegt': datetime.now().isoformat(timespec='seconds'), 'kunde': KUNDE, 'bestellungen': [], 'sendungen': [], 'jobs': [],
                   'artworks': [], 'belege': [], 'mails': [], 'hinweis': 'Bestell-IDs gehören in docker/bereinigen/bestellungen-loeschen.txt'}


# ---------------------------------------------------------------- Helfer
def sql(q: str) -> list[list[str]]:
    p = subprocess.run(['docker', 'exec', 'shopware', 'mysql', '-uroot', '-proot', 'shopware', '--default-character-set=utf8mb4', '-N', '-B', '-e', q],
                       capture_output=True, text=True)
    if p.returncode != 0:
        raise RuntimeError('SQL: ' + p.stderr.replace('mysql: [Warning] Using a password on the command line interface can be insecure.', '').strip()[:300])
    return [[('' if c == 'NULL' else c) for c in l.split('\t')] for l in p.stdout.splitlines() if l]


def hexid(s: str) -> str:
    return re.sub(r'[^0-9a-f]', '', s.lower())


def mails() -> list[dict]:
    with urllib.request.urlopen(MAILCATCHER + '/messages', timeout=20) as r:
        return json.loads(r.read())


def warte(bedingung, sek=WARTEN, takt=10):
    """Ruft bedingung() bis zu sek Sekunden alle takt Sekunden auf; gibt (ok, letzter Wert) zurück."""
    ende = time.time() + sek
    wert = None
    while True:
        try:
            wert = bedingung()
        except Exception as e:  # noqa: BLE001 – Prüfung darf nie den Lauf abbrechen
            wert = (False, f'Fehler: {str(e)[:160]}')
        if wert and wert[0]:
            return wert
        if time.time() >= ende:
            return wert or (False, 'nichts')
        time.sleep(takt)


def melde(schritt: str, was: str, ok: bool, detail: str = '') -> bool:
    ergebnisse.append({'schritt': schritt, 'pruefung': was, 'ok': ok, 'detail': detail})
    print(f"  [{'ok ' if ok else 'ABW'}] {was}" + (f' – {detail}' if detail else ''), flush=True)
    return ok


def pruefe(schritt: str, was: str, bedingung, sek=WARTEN) -> bool:
    ok, d = warte(bedingung, sek)
    return melde(schritt, was, bool(ok), str(d)[:300])


class Lauf:
    nummer = ''
    order_id = ''
    ordo_order = ''
    mail_vorher: set = set()

    def __init__(self):
        self.mail_vorher = {m['id'] for m in mails()} if not any(x in sys.argv for x in ('--bestellung',)) else set()
        self.nur_nummer = '--bestellung' in sys.argv   # Fortsetzung: nur Mails, in deren Betreff die Bestellnummer steht

    # --- Stand lesen
    def positionen(self) -> list[dict]:
        rows = sql(f"select lower(hex(p.id)), s.technical_name, ifnull(st.technical_name,''), ifnull(cst.technical_name,'') "
                   f"from ld_ordo_position p join ld_ordo_order o on o.id=p.ordo_order_id "
                   f"join state_machine_state s on s.id=p.state_id left join ld_ordo_stage st on st.id=p.stage_id left join ld_ordo_stage cst on cst.id=p.customer_stage_id "
                   f"where o.order_id=unhex('{self.order_id}')")
        return [{'id': r[0], 'status': r[1], 'stufe': r[2], 'kundenstufe': r[3]} for r in rows]

    def zahlstatus(self) -> str:
        r = sql(f"select s.technical_name from order_transaction t join state_machine_state s on s.id=t.state_id where t.order_id=unhex('{self.order_id}') and t.version_id=unhex('0fa91ce3e96a4bc2be4bd9ce752c3425') and t.order_version_id=unhex('0fa91ce3e96a4bc2be4bd9ce752c3425') order by t.created_at desc limit 1")
        return r[0][0] if r else '?'

    def bestellstatus(self) -> str:
        r = sql(f"select s.technical_name from `order` o join state_machine_state s on s.id=o.state_id where o.id=unhex('{self.order_id}') and o.version_id=unhex('0fa91ce3e96a4bc2be4bd9ce752c3425')")
        return r[0][0] if r else '?'

    def liefer_status(self) -> str:
        r = sql(f"select s.technical_name from order_delivery d join state_machine_state s on s.id=d.state_id where d.order_id=unhex('{self.order_id}') and d.version_id=unhex('0fa91ce3e96a4bc2be4bd9ce752c3425') and d.order_version_id=unhex('0fa91ce3e96a4bc2be4bd9ce752c3425') limit 1")
        return r[0][0] if r else '?'

    def artwork(self) -> list[dict]:
        rows = sql(f"select lower(hex(id)), status, ifnull(delivery,'') from ld_proba_artwork where order_id=unhex('{self.order_id}')")
        return [{'id': r[0], 'status': r[1], 'ziel': r[2]} for r in rows]

    def jobs(self) -> list[dict]:
        rows = sql(f"select lower(hex(id)), job_number, status from ld_opus_job where order_id=unhex('{self.order_id}')")
        return [{'id': r[0], 'nummer': r[1], 'status': r[2]} for r in rows]

    def sendungen(self) -> list[dict]:
        rows = sql(f"select lower(hex(id)), status, ifnull(carrier_key,''), ifnull(tracking_codes,''), ifnull(origin,'') from ld_vectura_shipment where order_id=unhex('{self.order_id}')")
        return [{'id': r[0], 'status': r[1], 'carrier': r[2], 'tracking': r[3], 'herkunft': r[4]} for r in rows]

    def belege(self) -> list[str]:
        rows = sql(f"select dt.technical_name, d.document_number_hint from document d join document_type dt on dt.id=d.document_type_id "
                   f"where d.order_id=unhex('{self.order_id}') order by d.created_at") if False else \
               sql(f"select dt.technical_name, ifnull(json_unquote(json_extract(d.config,'$.documentNumber')),'') from document d join document_type dt on dt.id=d.document_type_id "
                   f"where d.order_id=unhex('{self.order_id}') order by d.created_at")
        return [f'{r[0]} {r[1]}'.strip() for r in rows]

    def ordo_fertig(self) -> str:
        r = sql(f"select ifnull(completed_at,'') from ld_ordo_order where order_id=unhex('{self.order_id}')")
        return r[0][0] if r else ''

    # --- Mails des Kunden zu dieser Bestellung
    def meine_mails(self) -> list[dict]:
        out = []
        for m in mails():
            if m['id'] in self.mail_vorher:
                continue
            an = ' '.join(m.get('recipients') or [])
            if self.nummer in (m.get('subject') or '') or (KUNDE in an and not self.nur_nummer):
                out.append(m)
        return out

    def mail_da(self, muster: str):
        def f():
            for m in self.meine_mails():
                if re.search(muster, m.get('subject') or '', re.I):
                    return True, m['subject']
            return False, 'keine Mail „' + muster + '“; vorhanden: ' + ' | '.join((m.get('subject') or '')[:60] for m in self.meine_mails())
        return f


# ---------------------------------------------------------------- Admin-API
def api(methode, pfad, body=None):
    from api import call
    return call(methode, pfad, body)


# ---------------------------------------------------------------- Schritte
def s1_bestellung(L: Lauf, trocken: bool, vorhanden: str | None) -> bool:
    print('Schritt 1: Bestellung (Standardkunde, SW10001, Vorkasse, Druckdaten)')
    import bestellen  # legt keine Daten an, liest nur Produkte/Lieferanten über die Admin-API
    if vorhanden:
        L.nummer = vorhanden
    else:
        puffer = io.StringIO()
        try:
            with contextlib.redirect_stdout(puffer):
                bestellen.main(ROLLE, not trocken)
        except Exception as e:  # noqa: BLE001
            print(puffer.getvalue())
            detail = str(e)
            if hasattr(e, 'url') and hasattr(e, 'read'):   # HTTPError: Adresse und Fehlertext der Antwort mitnehmen
                try:
                    detail = f'{e.code} bei {e.url.split("?")[0].replace("http://localhost", "")}: ' + e.read().decode(errors='replace')[:260]
                except Exception:  # noqa: BLE001
                    detail = f'{e.code} bei {e.url}'
            return melde('1 Bestellung', 'Bestellung über Store-API', False, detail[:400])
        text = puffer.getvalue()
        print('  ' + text.strip().replace('\n', '\n  '))
        if trocken:
            return melde('1 Bestellung', 'Trockenlauf: Produkt, Material und Zahlart vorhanden', True)
        m = re.search(r'Bestellung (\d+)', text)
        if not m:
            return melde('1 Bestellung', 'Bestellnummer erhalten', False, text.strip()[-250:])
        L.nummer = m.group(1)
    r = sql(f"select lower(hex(id)) from `order` where order_number='{L.nummer}'")
    if not r:
        return melde('1 Bestellung', f'Bestellung {L.nummer} in der Datenbank', False, 'nicht gefunden')
    L.order_id = r[0][0]
    testdaten['bestellungen'].append({'nummer': L.nummer, 'id': L.order_id})
    testdaten['hinweis_kunde'] = KUNDE
    melde('1 Bestellung', f'Bestellung {L.nummer} angelegt', True, f'Zahlstatus {L.zahlstatus()}, Bestellstatus {L.bestellstatus()}')
    ok = True
    if vorhanden:   # Fortsetzung: Stand von heute prüfen, nicht den Anfangsstand
        ok &= pruefe('1 Bestellung', 'Ordo-Auftragsakte und Position vorhanden', lambda: (bool(L.positionen()), [(p['status'], p['stufe']) for p in L.positionen()]), 30)
    else:
        ok &= pruefe('1 Bestellung', 'Zahlung offen (Vorkasse: „open“/„unconfirmed“)', lambda: (L.zahlstatus() in ('open', 'unconfirmed', 'authorized'), L.zahlstatus()), 20)
        ok &= pruefe('1 Bestellung', 'Ordo-Auftragsakte und Position vorhanden, Status „Wartet auf Zahlung“ (awaiting_payment)',
                     lambda: (any(p['status'] == 'awaiting_payment' for p in L.positionen()), [p['status'] for p in L.positionen()]), 90)
    ok &= pruefe('1 Bestellung', 'Proba-Akte vorhanden', lambda: (bool(L.artwork()), [a['status'] for a in L.artwork()]), 60)
    testdaten['artworks'] = [a['id'] for a in L.artwork()]
    ok &= pruefe('1 Bestellung', 'Mail „Bestellbestätigung“ an den Kunden', L.mail_da(r'Bestell(ung|bestätigung)|Ihre Bestellung'), 180)
    return bool(ok)


def s2_zahlung(L: Lauf) -> bool:
    print('Schritt 2: Zahlung buchen (Pecunia)')
    try:
        if L.zahlstatus() == 'paid':
            raise RuntimeError('schon bezahlt')
        antwort = api('POST', f'/api/_action/ld-pecunia/prepayment/{L.order_id}/paid', {})
        melde('2 Zahlung', 'Zahlungseingang gebucht (Pecunia-API)', True, json.dumps(antwort, ensure_ascii=False)[:120])
    except Exception as e:  # noqa: BLE001
        if L.zahlstatus() == 'paid':
            melde('2 Zahlung', 'Zahlungseingang gebucht (war schon bezahlt)', True)
        else:
            return melde('2 Zahlung', 'Zahlungseingang gebucht (Pecunia-API)', False, str(e)[:300])
    ok = True
    ok &= pruefe('2 Zahlung', 'Zahlstatus „bezahlt“ (paid)', lambda: (L.zahlstatus() == 'paid', L.zahlstatus()), 60)
    ok &= pruefe('2 Zahlung', 'Ordo-Position nicht mehr „wartet auf Zahlung“',
                 lambda: (all(p['status'] != 'awaiting_payment' for p in L.positionen()), [(p['status'], p['stufe']) for p in L.positionen()]), 90)
    ok &= pruefe('2 Zahlung', 'Mail „Zahlung eingegangen“', L.mail_da(r'Zahlung eingegangen'), 180)
    return bool(ok)


def s3_proba(L: Lauf) -> bool:
    print('Schritt 3: Proba – Prüfung und Freigabe')
    arts = L.artwork()
    if not arts:
        return melde('3 Proba', 'Proba-Akte vorhanden', False, 'keine Akte zur Bestellung')
    ok = True
    for a in arts:
        if a['status'] == 'released':
            melde('3 Proba', f"Akte {a['id'][:8]} schon übergeben (nicht erneut freigegeben)", True)
            continue
        akte = api('GET', f"/api/_action/ld-proba/artwork/{a['id']}")
        status = akte.get('status') or akte.get('state') or a['status']
        version = (akte.get('currentVersion') or {}).get('id') or akte.get('versionId') or akte.get('currentVersionId')
        if not version:
            for k in ('versions', 'files'):
                if akte.get(k):
                    version = (akte[k][-1] or {}).get('id')
                    break
        melde('3 Proba', f"Akte {a['id'][:8]} lesbar", bool(version), f'Status {a["status"]}; Version {"vorhanden" if version else "nicht gefunden – Antwortschlüssel: " + ",".join(sorted(akte)[:15])}')
        if not version:
            ok = False
            continue
        offen = [c for c in (akte.get('checklist') or []) if not c.get('done') and not c.get('checked')]
        for c in offen:
            try:
                api('POST', f"/api/_action/ld-proba/artwork/{a['id']}/check-item/{c['id']}", {'versionId': version, 'done': True})
            except Exception as e:  # noqa: BLE001
                melde('3 Proba', f"Checklistenpunkt „{c.get('label') or c.get('key') or c['id']}“ abhaken", False, str(e)[:200]); ok = False
        melde('3 Proba', f'Checkliste abgehakt ({len(offen)} offene Punkte)', True)
        try:
            api('POST', f"/api/_action/ld-proba/artwork/{a['id']}/approve", {'versionId': version})
            melde('3 Proba', 'Daten freigegeben (approve)', True)
        except Exception as e:  # noqa: BLE001
            melde('3 Proba', 'Daten freigegeben (approve)', False, str(e)[:300]); ok = False; continue
        try:
            api('POST', f"/api/_action/ld-proba/artwork/{a['id']}/release", {'versionId': version})
            melde('3 Proba', 'Für Produktion übergeben (release)', True)
        except Exception as e:  # noqa: BLE001
            melde('3 Proba', 'Für Produktion übergeben (release)', False, str(e)[:300]); ok = False
    ok &= pruefe('3 Proba', 'Proba-Stand „übergeben/released“', lambda: (all(a['status'] in ('released', 'handed_over') for a in L.artwork()), [a['status'] for a in L.artwork()]), 90)
    ok &= pruefe('3 Proba', 'Opus-Auftrag angelegt', lambda: (bool(L.jobs()), L.jobs()), 120)
    testdaten['jobs'] = [j['id'] for j in L.jobs()]
    ok &= pruefe('3 Proba', 'Ordo-Position „Für Produktion frei/in Produktion“ (released/in_production)',
                 lambda: (all(p['status'] in ('released', 'in_production') for p in L.positionen()), [(p['status'], p['stufe']) for p in L.positionen()]), 90)
    ok &= pruefe('3 Proba', 'Mail „in Bearbeitung“ (nach Datenfreigabe)', L.mail_da(r'in Bearbeitung|Daten.*(geprüft|freigegeben)'), 180)
    return bool(ok)


def s4_produktion(L: Lauf) -> bool:
    print('Schritt 4: Produktion (Opus-Arbeitsgänge)')
    jobs = L.jobs()
    if not jobs:
        return melde('4 Produktion', 'Opus-Auftrag vorhanden', False, 'keiner')
    ok = True
    for j in jobs:
        if j['status'] in ('done', 'finished', 'completed'):
            continue
        for runde in range(40):
            job = api('GET', f"/api/_action/ld-opus/job/{j['id']}")
            steps = job.get('steps') or (job.get('job') or {}).get('steps') or []
            rest = [s for s in steps if (s.get('status') or s.get('statusKey')) in ('waiting', 'in_progress', 'ready', 'open')]
            if not steps:
                melde('4 Produktion', f"Auftrag {j['nummer']}: Arbeitsgänge lesbar", False, 'keine steps – Schlüssel: ' + ','.join(sorted(job)[:15]))
                ok = False
                break
            if not rest:
                break
            s = rest[0]
            sid = s['id']
            try:
                stat = s.get('status') or s.get('statusKey')
                if stat == 'waiting':
                    api('POST', f'/api/_action/ld-opus/step/{sid}/start', {'expectedStatus': 'waiting'})
                    stat = 'in_progress'
                # Opus 0.11: Prüfliste wie ein Mitarbeiter abhaken (alle Punkte ok), sonst 422 OPUS__CHECKLIST_INCOMPLETE
                cl = s.get('checklist') if isinstance(s.get('checklist'), dict) else None
                if cl is None:
                    akt = api('GET', f"/api/_action/ld-opus/job/{j['id']}")
                    for s2 in akt.get('steps') or (akt.get('job') or {}).get('steps') or []:
                        if s2.get('id') == sid and isinstance(s2.get('checklist'), dict):
                            cl = s2['checklist']
                body = {'expectedStatus': stat}
                if cl and cl.get('items'):
                    body['checklist'] = [{'key': i['key'], 'ok': True} for i in cl['items']]
                api('POST', f'/api/_action/ld-opus/step/{sid}/finish', body)
            except Exception as e:  # noqa: BLE001
                melde('4 Produktion', f"Arbeitsgang „{s.get('stationName') or s.get('label') or sid[:8]}“ beenden", False, str(e)[:300])
                ok = False
                break
        else:
            melde('4 Produktion', 'Arbeitsgänge in 40 Runden fertig', False, 'zu viele Runden'); ok = False
    ok &= pruefe('4 Produktion', 'Opus-Auftrag fertig', lambda: (all(j['status'] in ('done', 'finished', 'completed') for j in L.jobs()), [j['status'] for j in L.jobs()]), 90)
    ok &= pruefe('4 Produktion', 'Ordo-Position „versandbereit“ (ready_to_ship)',
                 lambda: (all(p['status'] == 'ready_to_ship' for p in L.positionen()), [(p['status'], p['stufe']) for p in L.positionen()]), 120)
    return bool(ok)


def s5_versand(L: Lauf) -> bool:
    print('Schritt 5: Versand (Vectura, Sandbox-Paketschein)')
    bereit = all(p['status'] == 'ready_to_ship' for p in L.positionen())
    melde('5 Versand', 'Vor dem Paketschein ist die Position „versandbereit“ (ready_to_ship)', bereit, f"Stand: {[(p['status'], p['stufe']) for p in L.positionen()]}")
    if any(x['status'] == 'shipped' for x in L.sendungen()):
        melde('5 Versand', 'Paketschein erstellt', True, 'übersprungen: es gibt schon eine Sendung (kein zweiter Schein)')
        antwort = None
    else:
      try:
        antwort = api('POST', f'/api/_action/ld-vectura/order/{L.order_id}/label', {'notifyCustomer': True})
        melde('5 Versand', 'Paketschein erstellt (Vectura-API)', True, json.dumps(antwort, ensure_ascii=False)[:140])
      except Exception as e:  # noqa: BLE001
        return melde('5 Versand', 'Paketschein erstellt (Vectura-API)', False, str(e)[:300])
    ok = True
    ok &= pruefe('5 Versand', 'Vectura-Sendung vorhanden, Sendungsnummer „TEST-…“',
                 lambda: (bool(L.sendungen()) and 'TEST-' in L.sendungen()[0]['tracking'], L.sendungen()), 60)
    testdaten['sendungen'] = [s['id'] for s in L.sendungen()]
    ok &= pruefe('5 Versand', 'Ordo-Position „versendet“ (shipped)', lambda: (all(p['status'] in ('shipped', 'delivered') for p in L.positionen()), [(p['status'], p['stufe']) for p in L.positionen()]), 120)
    ok &= pruefe('5 Versand', 'Lieferstatus der Bestellung „versandt“ (shipped)', lambda: (L.liefer_status() in ('shipped', 'delivered'), L.liefer_status()), 60)
    ok &= pruefe('5 Versand', 'Mail „komplett versandt“ mit Sendungsnummer', L.mail_da(r'versandt|unterwegs'), 180)
    return bool(ok)


def s6_rechnung(L: Lauf) -> bool:
    print('Schritt 6: Rechnung und Endstand')
    ok = True
    ok &= pruefe('6 Rechnung', 'Rechnung (Beleg) zur Bestellung vorhanden', lambda: (any('invoice' in b for b in L.belege()), L.belege()), 120)
    testdaten['belege'] = L.belege()
    ok &= pruefe('6 Rechnung', 'Mail zur Rechnung („Neues Dokument“/Rechnung)', L.mail_da(r'Dokument|Rechnung'), 180)
    ok &= pruefe('6 Rechnung', 'Bestellung „abgeschlossen“ (completed) bzw. Ordo-Auftrag erledigt', lambda: (L.bestellstatus() == 'completed' or bool(L.ordo_fertig()), f'Bestellung {L.bestellstatus()}, Ordo abgeschlossen am {L.ordo_fertig() or "–"}'), 90)
    return bool(ok)


def mail_abgleich(L: Lauf) -> bool:
    erwartet = [r'Bestell', r'Zahlung eingegangen', r'in Bearbeitung|geprüft|freigegeben', r'versandt|unterwegs', r'Dokument|Rechnung', r'Zahlung(saufforderung| offen)|Bitte überweisen|Vorkasse']
    unerwartet = [m.get('subject') or '' for m in L.meine_mails() if not any(re.search(e, m.get('subject') or '', re.I) for e in erwartet)]
    betreffe = [m.get('subject') or '' for m in L.meine_mails()]
    doppelt = sorted({b for b in betreffe if betreffe.count(b) > 1})
    melde('Mails', 'Keine Mail doppelt (gleicher Betreff)', not doppelt, ('doppelt: ' + ' | '.join(doppelt)) if doppelt else '')
    testdaten['mails'] = betreffe
    return melde('Mails', 'Nur erwartete Mails im MailCatcher (E-10)', not unerwartet,
                 ('unerwartet: ' + ' | '.join(unerwartet)) if unerwartet else f'{len(L.meine_mails())} Mails, alle erwartet: ' + ' | '.join(m.get("subject") or "" for m in L.meine_mails()))


# ---------------------------------------------------------------- Hauptprogramm
def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument('--bestellung', help='vorhandene Bestellnummer fortsetzen (keine neue Bestellung)')
    ap.add_argument('--trocken', action='store_true')
    ap.add_argument('--ab', type=int, default=1, help='ab Schritt 1–6 beginnen (mit --bestellung)')
    ap.add_argument('--ohne-bericht', action='store_true')
    a = ap.parse_args()
    print(f'Durchlauf D1 – {datetime.now():%d.%m.%Y %H:%M} – Testsystem LD-DEV')
    try:
        L = Lauf()
    except Exception as e:  # noqa: BLE001
        print('MailCatcher nicht erreichbar:', e, file=sys.stderr)
        return 2
    schritte = [lambda: s1_bestellung(L, a.trocken, a.bestellung), lambda: s2_zahlung(L), lambda: s3_proba(L), lambda: s4_produktion(L), lambda: s5_versand(L), lambda: s6_rechnung(L)]
    if a.trocken:
        s1_bestellung(L, True, None)
        return 0 if all(r['ok'] for r in ergebnisse) else 2
    abbruch = None
    if a.ab > 1:
        if not a.bestellung:
            print('--ab braucht --bestellung'); return 2
        L.nummer = a.bestellung
        r = sql(f"select lower(hex(id)) from `order` where order_number='{L.nummer}'")
        if not r:
            print(f'Bestellung {L.nummer} nicht gefunden'); return 2
        L.order_id = r[0][0]
        testdaten['bestellungen'].append({'nummer': L.nummer, 'id': L.order_id})
        testdaten['artworks'] = [x['id'] for x in L.artwork()]
        testdaten['jobs'] = [x['id'] for x in L.jobs()]
        print(f'Fortsetzung mit Bestellung {L.nummer} ab Schritt {a.ab} (Schritte davor nicht erneut geprüft)')
    for i, f in enumerate(schritte, 1):
        if i < a.ab:
            continue
        if abbruch:
            melde(f'{i}', f'Schritt {i} übersprungen', False, f'wegen Abweichung in Schritt {abbruch}')
            continue
        try:
            ok = f()
        except Exception as e:  # noqa: BLE001
            ok = melde(f'{i}', f'Schritt {i}', False, f'Ausnahme: {e}'[:300])
        if not ok:
            abbruch = i if i in (1, 2) else None   # nach einer Abweichung ab Schritt 3 weiterspielen, soweit der Stand es zulässt
            if i == 1 and not L.order_id:
                break
    if L.order_id:
        mail_abgleich(L)
    n_abw = sum(1 for r in ergebnisse if not r['ok'])
    print(f'\nZusammenfassung: {len(ergebnisse) - n_abw} ok, {n_abw} Abweichungen; Bestellung {L.nummer or "–"}')
    if not a.ohne_bericht and L.order_id:
        ziel = HIER / 'ergebnis'
        ziel.mkdir(exist_ok=True)
        z = datetime.now().strftime('%Y-%m-%d-%H%M')
        (ziel / f'd1-testdaten-{z}.json').write_text(json.dumps(testdaten, ensure_ascii=False, indent=1), encoding='utf-8')
        (ziel / f'd1-testdaten-{z}.txt').write_text('\n'.join(b['id'] for b in testdaten['bestellungen']) + '\n', encoding='utf-8')
        zeilen = [f'# Durchlauf D1 {datetime.now():%d.%m.%Y %H:%M}', '', f'Bestellung {L.nummer}, Kunde {KUNDE}', '', '| Schritt | Prüfung | Ergebnis | Hinweis |', '|---|---|---|---|']
        zeilen += [f"| {r['schritt']} | {r['pruefung']} | {'ok' if r['ok'] else '**ABW**'} | {r['detail'].replace('|', '/')} |" for r in ergebnisse]
        zeilen += ['', f'Zusammenfassung: {len(ergebnisse) - n_abw} ok, {n_abw} Abweichungen.']
        (ziel / f'd1-{z}.md').write_text('\n'.join(zeilen) + '\n', encoding='utf-8')
        print(f'Bericht: {ziel / ("d1-" + z + ".md")}\nTestdaten: {ziel / ("d1-testdaten-" + z + ".txt")} (und .json)')
    return 1 if n_abw else 0


if __name__ == '__main__':
    sys.exit(main())

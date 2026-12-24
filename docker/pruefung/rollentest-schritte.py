"""Schritte für docker/browser --steps: ruft alle Stationen und Seiten der Soll-Datei für EINE angemeldete Rolle auf.

Wird von rollentest.py aufgerufen (nicht von Hand). Liest /steps/job.json (Rolle, Stationen, Seiten) und schreibt
/out/rollentest.json. Nichts wird gespeichert oder geändert; es wird nur gelesen und navigiert.
"""
import json
import re
import time
from pathlib import Path

DENIED_RE = re.compile(r'Zugriff verweigert|Access denied|Sie haben keine Berechtigung|nicht berechtigt', re.I)
VIEW_RE = re.compile(r'nur an\.|nur an:|nur ansehen|siehst .{0,60} nur an|Nur ansehen', re.I)
SENTENCE_RE = re.compile(r'nur mit (dem )?Recht|Ihnen fehlt|fehlt (das|Ihnen)|keine Berechtigung für', re.I)

PAGE_JS = '''() => {
  const main = document.querySelector('.ldd-workspace-frame__content, .ldd-workspace-frame__main, .sw-page__main-content, .sw-admin-main, main');
  const txt = (main || document.body).innerText || '';
  const cards = [...document.querySelectorAll('.mt-card, .sw-card, .ldd-info-card, .ldd-work-card, .ldd-section, .ldd-station-head')]
      .filter(e => e.getClientRects().length);
  const empty = cards.filter(e => (e.innerText || '').replace(/\\s+/g, '').length < 4).length;
  return {hash: location.hash, txt: txt.slice(0, 4000),
          readonly: !!document.querySelector('.ldd-workspace-frame__readonly, .ldd-view-note'),
          rahmen: !!document.querySelector('.ldd-workspace-frame__content'),
          knoepfe: [...document.querySelectorAll('.ldd-workspace-frame__content button.mt-button--primary, .ldd-workspace-frame__content button[class*="primary"]')].filter(b => b.getClientRects().length && !b.disabled).map(b => b.innerText.trim()).filter(Boolean).slice(0, 5),
          priv: !!document.querySelector('.sw-privilege-error, [class*="privilege-error"]'),
          cards: cards.length, empty: empty};
}'''

WORKSPACES_JS = '''() => { const out = []; let gruppe = '';
  for (const el of document.querySelectorAll('.ldd-workspace-frame__rail-scroll > *')) {
    if (el.matches('.ldd-workspace-frame__rail-group')) { gruppe = (el.innerText || '').trim(); continue; }
    const a = el.querySelector('a.ldd-workspace-frame__rail-workspace:not(.ldd-workspace-frame__rail-home)');
    if (a) out.push({title: a.getAttribute('title') || a.innerText.trim(), gruppe: gruppe, eintraege: el.querySelectorAll('.ldd-workspace-frame__rail-entry').length});
    else if (el.matches('a.ldd-workspace-frame__rail-workspace:not(.ldd-workspace-frame__rail-home)')) out.push({title: el.getAttribute('title') || el.innerText.trim(), gruppe: gruppe, eintraege: 0});
  } return out; }'''

ENTRIES_JS = '''() => { const out = []; let gruppe = ''; let nr = 0;
  for (const el of document.querySelectorAll('.ldd-workspace-frame__rail-scroll > *')) {
    if (el.matches('.ldd-workspace-frame__rail-group')) { gruppe = (el.innerText || '').trim(); continue; }
    for (const a of el.querySelectorAll('.ldd-workspace-frame__rail-entry:not(.ldd-workspace-frame__rail-quiet):not(.ldd-workspace-frame__rail-setup)')) {
      const t = a.querySelector('.ldd-workspace-frame__rail-text'); out.push({label: (t ? t.innerText : a.innerText).trim().replace(/\\s+/g, ' '), gruppe: gruppe, nr: nr++});
    }
  } return out; }'''

RAIL_JS = '''() => [...document.querySelectorAll('.ldd-workspace-frame__rail a[href]')].map(a => ({
  href: a.getAttribute('href').replace(/^.*#/, '#'),
  cls: a.className,
  label: (a.querySelector('.ldd-workspace-frame__rail-text') || a).innerText.trim().replace(/\\s+/g, ' ')}))'''


def norm(h: str) -> str:
    return re.sub(r'[?].*$', '', h or '').rstrip('/')


def run(page):
    job = json.loads(Path('/steps/job.json').read_text(encoding='utf-8'))
    errs: list[str] = []
    bad: list[str] = []
    page.on('console', lambda m: errs.append(m.text[:300]) if m.type == 'error' else None)
    page.on('pageerror', lambda e: errs.append('PAGEERROR ' + str(e)[:300]))
    page.on('response', lambda r: bad.append(f'{r.status} {r.url.split("?")[0][-110:]}') if r.status >= 400 else None)

    def settle(extra=1200):
        try:
            page.wait_for_load_state('networkidle', timeout=25000)
        except Exception:
            pass
        page.wait_for_timeout(extra)

    def lies():
        """Seite lesen; wartet bis zu 8 s, bis der Rahmen mit Inhalt da ist (Weiterleitungen und späte Hinweiszeile abwarten)."""
        info = page.evaluate(PAGE_JS)
        for _ in range(4):
            if info['rahmen'] and len(re.sub(r'\s+', '', info['txt'])) >= 40:
                break
            page.wait_for_timeout(2000)
            info = page.evaluate(PAGE_JS)
        return info

    # 1. Leiste lesen (Admin-Design 4.19: Einträge sind <a href="#"> ohne Ziel, das Ziel entsteht erst beim Klick;
    #    Gruppen „Mein Arbeitsplatz“, „Andere ansehen“, „Einrichtung“; Pfeil je Arbeitsplatz klappt dessen Einträge auf)
    page.evaluate('h => { location.hash = h }', job['start'])
    settle(4000)
    # Auf langsamer NAS braucht die Leiste 7–11 s (24.12.): warten, bis der Platzhalter weg ist, sonst fehlen scheinbar Stationen
    try:
        page.wait_for_selector('.ldd-workspace-frame__rail-group', timeout=45000)
        page.wait_for_timeout(1500)
    except Exception:
        pass

    def aufklappen():
        for sel in ('.ldd-workspace-frame__rail-group[aria-expanded="false"]',
                    '.ldd-workspace-frame__rail-arrow[aria-expanded="false"]',
                    '.ldd-workspace-frame__rail-quiet[aria-expanded="false"]'):
            fehlversuche = 0
            for _ in range(40):
                l = page.locator(sel)
                if not l.count():
                    break
                try:
                    l.first.click(timeout=4000); page.wait_for_timeout(250)
                except Exception:
                    fehlversuche += 1      # Zähler laden nach und verschieben die Leiste: noch einmal statt aufgeben
                    if fehlversuche >= 4:
                        break
                    page.wait_for_timeout(1000)

    aufklappen()
    rail: dict[str, str] = {}      # Stationsbeschriftung -> Hash (durch Anklicken ermittelt)
    arbeitsplaetze: list[dict] = []
    for i, w in enumerate(page.evaluate(WORKSPACES_JS)):
        w['idx'] = i
        arbeitsplaetze.append(w)
    # Stationseinträge je Block (nicht Einrichtung) anklicken und den Hash lesen
    eintraege = page.evaluate(ENTRIES_JS)
    for e in eintraege:
        if e['gruppe'].lower() == 'einrichtung' or e['label'] in rail:
            continue
        # Position erst beim Klick bestimmen (Zähler laden nach und verschieben Einträge), dann bis 8 s auf den Seitenwechsel warten
        for _versuch in range(2):
            try:
                nr = next((x['nr'] for x in page.evaluate(ENTRIES_JS) if x['label'] == e['label'] and x['gruppe'] == e['gruppe']), None)
                if nr is None:
                    aufklappen(); continue
                vorher = page.evaluate('() => location.hash')
                page.locator('.ldd-workspace-frame__rail-entry:not(.ldd-workspace-frame__rail-quiet):not(.ldd-workspace-frame__rail-setup)').nth(nr).click(timeout=6000)
                page.wait_for_function("v => location.hash !== v && location.hash !== '#' && location.hash !== ''", arg=vorher, timeout=8000)
                page.wait_for_timeout(300)
                rail[e['label']] = page.evaluate('() => location.hash')
                break
            except Exception:
                page.wait_for_timeout(500)
        if page.locator('.ldd-workspace-frame__rail-group[aria-expanded="false"], .ldd-workspace-frame__rail-arrow[aria-expanded="false"], .ldd-workspace-frame__rail-quiet[aria-expanded="false"]').count():
            aufklappen()   # nach dem Klick klappt die Leiste die anderen Arbeitsplätze und „ohne Arbeit“ wieder zu
    blocks = [w['title'] for w in arbeitsplaetze if w['gruppe'].strip().lower() != 'einrichtung']

    def visit(name: str, href: str) -> dict:
        errs.clear(); bad.clear()
        r = {'name': name, 'angefragt': href}
        t0 = time.time()
        try:
            page.evaluate('h => { location.hash = h }', href)
            settle(1500)
            info = lies()
        except Exception as e:
            r.update(zustand='Fehler', detail='Seite nicht lesbar: ' + str(e)[:150], fehler=[], sek=round(time.time() - t0, 1))
            return r
        txt = info['txt']
        problems = []
        denied = info['priv'] or bool(DENIED_RE.search(txt)) and not SENTENCE_RE.search(txt)
        umgeleitet = norm(info['hash']) != norm(href) and not norm(info['hash']).startswith(norm(href) + '/')
        if denied:
            zustand = 'Zugriff verweigert'
            problems.append('Shopware-Seite „Zugriff verweigert“')
        elif umgeleitet:
            zustand = 'umgeleitet'
            problems.append('stille Umleitung nach ' + norm(info['hash']))
        elif SENTENCE_RE.search(txt) and len(txt) < 400:
            zustand = 'nicht da'
        elif info['readonly'] or VIEW_RE.search(txt):
            zustand = 'ansehen'
        else:
            zustand = 'bearbeiten'
        if zustand in ('ansehen', 'bearbeiten') and len(re.sub(r'\s+', '', txt)) < 40:
            problems.append('leere Seite')
        if info['empty']:
            problems.append(f"{info['empty']} leere Karte(n) von {info['cards']}")
        konsole = list(dict.fromkeys(errs))[:5]
        http = [b for b in dict.fromkeys(bad) if not re.match(r'^404 .*\.(js|css|map|svg|png|woff2?)$', b)][:5]
        if konsole:
            problems.append(f'{len(konsole)} Konsolenfehler')
        if any(b.startswith(('5', '403')) for b in http):
            problems.append('HTTP ' + '; '.join(b for b in http if b.startswith(('5', '403')))[:120])
        r.update(zustand=zustand, probleme=problems, konsole=konsole, http=http, endhash=info['hash'], sek=round(time.time() - t0, 1),
                 text=txt[:160].replace('\n', ' '), knoepfe=info['knoepfe'])
        return r

    ergebnisse = []
    # 2. Arbeitsplätze in der Leiste: anklicken, Zustand lesen
    for w in arbeitsplaetze:
        errs.clear(); bad.clear()
        einr = w['gruppe'].strip().lower() == 'einrichtung'
        r = {'name': w['title'], 'art': 'einrichtung' if einr else 'leiste', 'gruppe': w['gruppe'], 'in_leiste': True, 'angefragt': 'Klick in der Leiste'}
        t0 = time.time()
        try:
            if page.locator('.ldd-workspace-frame__rail-group[aria-expanded="false"]').count():
                aufklappen()
            page.locator('a.ldd-workspace-frame__rail-workspace:not(.ldd-workspace-frame__rail-home)').nth(w['idx']).click(timeout=8000)
            settle(2000)
            info = lies()
            txt = info['txt']
            probleme = []
            denied = info['priv'] or (bool(DENIED_RE.search(txt)) and not SENTENCE_RE.search(txt))
            if denied:
                zustand = 'Zugriff verweigert'; probleme.append('Shopware-Seite „Zugriff verweigert“')
            else:
                zustand = 'ansehen' if (info['readonly'] or VIEW_RE.search(txt)) else 'bearbeiten'
            if len(re.sub(r'\s+', '', txt)) < 40:
                probleme.append('leere Seite')
            if info['empty']:
                probleme.append(f"{info['empty']} leere Karte(n) von {info['cards']}")
            konsole = list(dict.fromkeys(errs))[:5]
            http = [x for x in dict.fromkeys(bad) if not re.match(r'^404 .*\.(js|css|map|svg|png|woff2?)$', x)][:5]
            if konsole:
                probleme.append(f'{len(konsole)} Konsolenfehler')
            if any(x.startswith(('5', '403')) for x in http):
                probleme.append('HTTP ' + '; '.join(x for x in http if x.startswith(('5', '403')))[:140])
            r.update(zustand=zustand, probleme=probleme, konsole=konsole, http=http, endhash=info['hash'], text=txt[:160].replace('\n', ' '), knoepfe=info['knoepfe'])
        except Exception as e:
            r.update(zustand='Fehler', probleme=['Seite nicht lesbar: ' + str(e)[:120]], konsole=[], http=[])
        r['sek'] = round(time.time() - t0, 1)
        ergebnisse.append(r)
    # 3. Stationen: nur wenn die Leiste Einträge liefert; sonst eine Meldung statt vieler
    ohne_stationen = not rail
    for name in job['stationen']:
        href = rail.get(name)
        if not href:
            ergebnisse.append({'name': name, 'art': 'station', 'zustand': 'nicht da', 'probleme': [], 'in_leiste': False, 'ohne_stationen': ohne_stationen})
            continue
        r = visit(name, href); r['art'] = 'station'; r['in_leiste'] = True
        ergebnisse.append(r)
    for s in job['seiten']:
        r = visit(s['name'], s['hash']); r['art'] = 'seite'; r['in_leiste'] = False
        ergebnisse.append(r)
    Path('/out/rollentest.json').write_text(json.dumps({'user': job['user'], 'leiste_arbeitsplaetze': blocks, 'leiste_gruppen': {w['title']: w['gruppe'] for w in arbeitsplaetze},
                                                         'leiste_eintraege': sorted(rail), 'ohne_stationen': ohne_stationen, 'ergebnisse': ergebnisse}, ensure_ascii=False, indent=1), encoding='utf-8')
    print(f'rollentest: {len(ergebnisse)} Seiten gelesen, Leiste {len(rail)} Stationseinträge in {len(blocks)} Arbeitsplätzen')

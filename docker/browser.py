"""Browser-Prüfung der Administration auf LD-DEV (nur Testsystem, nur http://localhost).

Läuft im Playwright-Container (siehe docker/browser). Meldet sich mit einem Test-Zugang an, öffnet eine Seite
der Administration und gibt den sichtbaren Text, Konsolenfehler und auf Wunsch ein Bildschirmfoto aus.
Passwörter werden nie ausgegeben.
"""
import argparse
import re
import sys
from pathlib import Path

from playwright.sync_api import sync_playwright

BASE = 'http://localhost'
WORK = Path('/work')


def credentials(user: str) -> tuple[str, str]:
    """admin aus zugaenge.md, sonst docker/backups/admin-test-<user>.local.txt (Zeilen „Benutzer:“/„Passwort:“)."""
    if user == 'admin':
        text = (WORK / 'zugaenge.md').read_text(encoding='utf-8')
        m = re.search(r'Administration \| http://ld-dev\.lan/admin \| `([^`]+)` / `([^`]+)`', text)
        if not m:
            sys.exit('admin-Zugang in zugaenge.md nicht gefunden')
        return m.group(1), m.group(2)
    f = WORK / 'backups' / f'admin-test-{user}.local.txt'
    if not f.exists():
        sys.exit(f'Kein Zugang {f.name} (vorhanden: admin, ' + ', '.join(
            p.name[len('admin-test-'):-len('.local.txt')] for p in sorted((WORK / 'backups').glob('admin-test-*.local.txt'))) + ')')
    text = f.read_text(encoding='utf-8')
    u = re.search(r'^\s*(?:benutzer(?:name)?|user(?:name)?|login)\s*[:=]\s*`?([^\s`]+)', text, re.I | re.M)
    p = re.search(r'^\s*(?:passwort|password|kennwort)\s*[:=]\s*`?([^\s`]+)', text, re.I | re.M)
    if not (u and p):
        sys.exit(f'{f.name}: Zeilen „Benutzer:“ und „Passwort:“ nicht gefunden – Datei bitte in dieses Format bringen')
    return u.group(1), p.group(1)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument('path', nargs='?', default='#/', help='Admin-Pfad, z. B. "#/ordo-einrichtung/rollen"')
    ap.add_argument('-u', '--user', default='admin')
    ap.add_argument('--shot', help='Bildschirmfoto nach /out/<name>.png')
    ap.add_argument('--wait', help='warten, bis dieser Text sichtbar ist')
    ap.add_argument('--js', help='JavaScript-Ausdruck im Seitenkontext auswerten und ausgeben')
    ap.add_argument('--steps', help='Python-Datei mit def run(page): … für mehrere Schritte (liegt unter /steps)')
    ap.add_argument('--width', type=int, default=1440)
    ap.add_argument('--max', type=int, default=6000, help='höchstens so viele Zeichen Text ausgeben')
    a = ap.parse_args()

    name, pw = credentials(a.user)
    errors: list[str] = []
    with sync_playwright() as pwr:
        browser = pwr.chromium.launch(args=['--disable-dev-shm-usage'])
        ctx = browser.new_context(viewport={'width': a.width, 'height': 900}, locale='de-DE')
        page = ctx.new_page()
        page.on('console', lambda m: errors.append(m.text) if m.type == 'error' else None)
        page.on('pageerror', lambda e: errors.append(str(e)))

        page.goto(f'{BASE}/admin', wait_until='load')
        user_field = page.locator('input[name="sw-field--username"], #sw-field--username').first
        user_field.wait_for(timeout=60000)
        user_field.fill(name)
        page.locator('input[type="password"]').first.fill(pw)
        page.locator('button[type="submit"]').first.click()
        # angemeldet, sobald die Admin-Hülle steht (Atom-CPU: großzügig warten)
        page.locator('.sw-admin-menu, .sw-desktop, .ldd-rail, [class*="ldd-workspace"]').first.wait_for(timeout=90000)
        page.wait_for_load_state('networkidle')

        path = a.path if a.path.startswith('#') else '#' + a.path.split('#', 1)[-1]
        page.evaluate('h => { location.hash = h }', path)   # ohne Neuladen, Anmeldung bleibt
        page.wait_for_timeout(1000)
        page.wait_for_load_state('networkidle')
        if a.wait:
            try:
                page.get_by_text(a.wait).first.wait_for(timeout=45000)
            except Exception:
                print(f'== Hinweis: Text „{a.wait}“ nach 45 s nicht sichtbar')
        else:
            page.wait_for_timeout(2500)

        if a.steps:
            scope: dict = {}
            exec(compile(Path('/steps', Path(a.steps).name).read_text(encoding='utf-8'), a.steps, 'exec'), scope)
            scope['run'](page)
            page.wait_for_load_state('networkidle')

        print(f'== Seite: {page.url}  (angemeldet als {a.user})')
        print(f'== Titel: {page.title()}')
        if a.js:
            print('== JS:', page.evaluate(a.js))
        main_el = page.locator('.sw-page__main-content, .sw-admin-main, main, body').first
        text = re.sub(r'\n{3,}', '\n\n', main_el.inner_text())
        print('== Text:')
        print(text[: a.max] + ('\n… (gekürzt)' if len(text) > a.max else ''))
        if a.shot:
            out = Path('/out') / (Path(a.shot).stem + '.png')
            page.screenshot(path=str(out), full_page=True)
            print(f'== Bildschirmfoto: {out.name}')
        print(f'== Konsolenfehler: {len(errors)}')
        seen: dict[str, int] = {}
        for e in errors:
            seen[e[:300]] = seen.get(e[:300], 0) + 1
        for e, n in list(seen.items())[:15]:
            print('  -', e, f'(×{n})' if n > 1 else '')
        browser.close()


if __name__ == '__main__':
    main()

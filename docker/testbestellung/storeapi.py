"""Store-API-Helfer (LD-DEV): Login eines Testkunden, Passwort aus docker/backups bzw. zugaenge.md, nie ausgeben."""
import json, re, sys, urllib.request
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from api import search
B = Path.home()/'projekte/sw6-entwicklung-lohndruckerei/docker/backups'
FILES = {'umgebung-standard@ld-dev.lan':'testkunde-umgebung-standard.local.txt','umgebung-gewerbe@ld-dev.lan':'testkunde-umgebung-gewerbe.local.txt',
 'umgebung-wiederverkaeufer@ld-dev.lan':'testkunde-umgebung-wiederverkaeufer.local.txt','umgebung-gewerbe-tag@ld-dev.lan':'testkunde-umgebung-gewerbe-tag.local.txt',
 'pecunia-mollie@ld-dev.lan':'testkunde-pecunia-mollie.local.txt'}
KEY = [s for s in search('sales-channel') if s['typeId']=='8a243080f92e4c719546314b577cf82b'][0]['accessKey']
def pw(email):
    t=(B/FILES[email]).read_text(); m=re.search(r'(?:passwort|password)\s*[:=]\s*`?(\S+?)`?\s*$',t,re.I|re.M); return m.group(1) if m else t.split()[-1]
def req(method, path, body=None, ctx=None):
    r=urllib.request.Request('http://localhost/store-api'+path, data=None if body is None else json.dumps(body).encode(), method=method)
    r.add_header('Host','ld-dev.lan')  # sonst erzeugt Shopware Links auf http://localhost (Bilder in Mails, Testtag 20.12.)
    r.add_header('sw-access-key',KEY); r.add_header('Content-Type','application/json'); r.add_header('Accept','application/json')
    if ctx: r.add_header('sw-context-token',ctx)
    with urllib.request.urlopen(r, timeout=300) as resp:
        return resp.headers.get('sw-context-token'), json.loads(resp.read() or b'{}')
def login(email):
    tok,_=req('POST','/account/login',{'username':email,'password':pw(email)}); return tok

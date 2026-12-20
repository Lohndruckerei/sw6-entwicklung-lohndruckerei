"""Testbestellungen für die Testphase über die Store-API (nur LD-DEV, nie Live).

Aufruf: python3 bestellen.py K[,L,...] [--write]
Ohne --write wird nur geprüft (Produkt, Material, Zahlart). Passwörter kommen aus docker/backups/*.local.txt
(storeapi.py) bzw. der admin-Zugang aus docker/zugaenge.md (api.py) und werden nie ausgegeben.
Wiederhergestellt am 20.12. (Skripte lagen vorher im Scratchpad und gingen beim VM-Neustart verloren).
"""
import sys, json, hashlib, urllib.request, urllib.parse
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from api import search
from storeapi import req, login, KEY

SUP = {s['id']: s['supplierNumber'] for s in search('ld-supplier', {'limit': 50})}
DEF = {a['materialId']: SUP[a['supplierId']] for a in search('ld-supplier-material', {'limit': 500}) if a['isDefault']}
PROD = {p['productNumber']: p['id'] for p in search('product', {'limit': 500, 'filter': [{'type': 'equals', 'field': 'parentId', 'value': None}]})}
SHIP = {m['technicalName']: m['id'] for m in search('shipping-method', {'limit': 50})}
PAY = {m['technicalName']: m['id'] for m in search('payment-method', {'limit': 50})}

# Rolle: Kunde, Produktnummer, Ziel-Lieferant (Konfigurator) bzw. None (einfacher Artikel), Menge, Versandart,
#        Zahlart, Optionen (Konfigurator), Ausgang der Sandbox-Zahlung (None = keine Sandbox)
ROLLEN = {
    'F': ('umgebung-gewerbe@ld-dev.lan', 'SW10001', 'INTERN', 3, 'shipping_standard', 'payment_prepayment', {}, None),
    'G': ('umgebung-wiederverkaeufer@ld-dev.lan', 'SW10001', 'INTERN', 1, 'shipping_standard', 'payment_prepayment', {}, None),
    'H': ('umgebung-gewerbe@ld-dev.lan', 'SW10001', 'INTERN', 1, 'shipping_standard', 'payment_prepayment', {}, None),
    'J': ('umgebung-wiederverkaeufer@ld-dev.lan', 'SW10104', 'COMDATEK', 1, 'shipping_standard', 'payment_prepayment', {}, None),
    # Testtag 20.12.
    'P1': ('umgebung-gewerbe-tag@ld-dev.lan', 'SW10001', 'INTERN', 1, 'shipping_standard', 'ld_pecunia_invoice_30', {}, None),
    'P2': ('umgebung-gewerbe-tag@ld-dev.lan', 'SW10001', 'INTERN', 1, 'shipping_standard', 'ld_pecunia_invoice_30', {}, None),
    'P3': ('umgebung-gewerbe-tag@ld-dev.lan', 'SW10001', 'INTERN', 1, 'shipping_standard', 'ld_pecunia_invoice_30', {}, None),
    'K': ('umgebung-gewerbe@ld-dev.lan', 'SW10001', 'INTERN', 1, 'shipping_standard', 'payment_prepayment', {'schnitt': 'kontur'}, None),
    'L': ('umgebung-gewerbe@ld-dev.lan', 'SBX-TEST-1', None, 1, 'shipping_standard', 'ld_pecunia_sandbox', {}, 'paid'),
    'M': ('umgebung-gewerbe@ld-dev.lan', 'SW10001', 'INTERN', 1, 'shipping_standard', 'ld_pecunia_sandbox', {}, 'failed'),
    'N': ('umgebung-standard@ld-dev.lan', 'SW10001', 'INTERN', 1, 'shipping_standard', 'payment_prepayment', {}, None),
}

# Eigene Kommentare (Pecunia 16.21 Mahnwesen)
KOMMENTAR = {f'P{i}': f'Pecunia-Testphase Mahnwesen 20.12. Fall {i}' for i in (1, 2, 3)}


def pdf(wmm, hmm, b=3, kontur=False):
    k = 72 / 25.4; W, H = (wmm + 2 * b) * k, (hmm + 2 * b) * k; bp = b * k
    content = b"0.6 0.2 0 0 k 0 0 %.2f %.2f re f" % (W, H)
    res = b""
    if kontur:  # Schneidlinie als Volltonfarbe CutContour (100 % Magenta, überdruckend), 10 mm innerhalb des Endformats
        i = bp + 10 * k
        content += b" q /GS0 gs /CS0 CS 1 SCN 0.25 w %.2f %.2f %.2f %.2f re S Q" % (i, i, W - 2 * i, H - 2 * i)
        res = b"/Resources<</ColorSpace<</CS0[/Separation/CutContour/DeviceCMYK<</FunctionType 2/Domain[0 1]/C0[0 0 0 0]/C1[0 1 0 0]/N 1>>]>>/ExtGState<</GS0<</OP true/op true/OPM 1>>>>>>"
    objs = [b"<</Type/Catalog/Pages 2 0 R>>", b"<</Type/Pages/Kids[3 0 R]/Count 1>>",
            b"<</Type/Page/Parent 2 0 R/MediaBox[0 0 %.2f %.2f]/BleedBox[0 0 %.2f %.2f]/TrimBox[%.2f %.2f %.2f %.2f]/Contents 4 0 R" % (W, H, W, H, bp, bp, W - bp, H - bp) + res + b">>",
            b"<</Length %d>>stream\n" % len(content) + content + b"\nendstream"]
    out = b"%PDF-1.4\n"; offs = []
    for i, o in enumerate(objs, 1):
        offs.append(len(out)); out += b"%d 0 obj\n" % i + o + b"\nendobj\n"
    x = len(out); out += b"xref\n0 %d\n0000000000 65535 f \n" % (len(objs) + 1) + b"".join(b"%010d 00000 n \n" % o for o in offs)
    return out + b"trailer<</Size %d/Root 1 0 R>>\nstartxref\n%d\n%%%%EOF\n" % (len(objs) + 1, x)


def raw(method, path, data, ctx, ctype):
    r = urllib.request.Request('http://localhost/store-api' + path, data=data, method=method)
    for k, v in (('Host', 'ld-dev.lan'), ('sw-access-key', KEY), ('sw-context-token', ctx), ('Content-Type', ctype), ('Accept', 'application/json')):
        r.add_header(k, v)
    with urllib.request.urlopen(r, timeout=300) as resp:
        return json.loads(resp.read() or b'{}')


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *a, **k):
        return None


def storefront_get(url):
    """GET im Shop (Host ld-dev.lan über localhost), Weiterleitungen nicht folgen; gibt (Status, Location) zurück."""
    u = urllib.parse.urlsplit(url)
    r = urllib.request.Request('http://localhost' + u.path + ('?' + u.query if u.query else ''))
    r.add_header('Host', 'ld-dev.lan')
    try:
        with urllib.request.build_opener(NoRedirect).open(r, timeout=300) as resp:
            return resp.status, resp.headers.get('Location')
    except urllib.error.HTTPError as e:
        return e.code, e.headers.get('Location')


def artwork(ctx, rolle, li, w, h, kontur=False):
    data = pdf(w, h, kontur=kontur)
    _, up = req('POST', '/ld-proba/upload', {'fileName': f'testphase-{rolle}-{w}x{h}.pdf', 'size': len(data),
                                            'sha256': hashlib.sha256(data).hexdigest(), 'mimeType': 'application/pdf'}, ctx)
    raw('PUT', f"/ld-proba/upload/{up['uploadId']}/chunk/0", data, ctx, 'application/octet-stream')
    req('POST', f"/ld-proba/upload/{up['uploadId']}/complete", {'lineItemId': li['id']}, ctx)
    _, pa = req('PATCH', f"/ld-proba/cart/line-item/{li['id']}/artwork", {'uploadIds': [up['uploadId']]}, ctx)
    print('  Druckdaten', pa.get('state'))


def main(rolle, write):
    email, nr, ziel, menge, ship, zahlart, optionen, ausgang = ROLLEN[rolle]
    pid = PROD[nr]
    m = None
    if ziel:
        _, cfg = req('GET', f'/ld-mensura/product/{pid}/configurator')
        mats = [x for x in cfg['materials'] if DEF.get(x['id']) == ziel]
        m = mats[0]
        print(rolle, email, nr, 'Material', m['technicalName'], 'Ziel', ziel, 'Optionen', optionen or '-', 'Zahlart', zahlart)
    else:
        print(rolle, email, nr, '(einfacher Artikel)', 'Zahlart', zahlart)
    if not write:
        return
    ctx = login(email)
    req('DELETE', '/checkout/cart', None, ctx)
    req('PATCH', '/context', {'shippingMethodId': SHIP[ship], 'paymentMethodId': PAY[zahlart]}, ctx)
    if ziel:
        opts = dict(cfg['defaults'].get('options') or {}); opts.update(optionen)
        conf = {'productId': pid, 'materialId': m['id'], 'format': {'width': 500, 'height': 500}, 'motifs': 1,
                'perMotif': menge, 'options': opts}
        req('POST', '/ld-mensura/cart/add', {'configuration': conf}, ctx)
    else:
        req('POST', '/checkout/cart/line-item', {'items': [{'type': 'product', 'referencedId': pid, 'quantity': menge}]}, ctx)
    _, cart = req('GET', '/checkout/cart', None, ctx)
    li = [x for x in cart['lineItems'] if x['type'] == 'product'][-1]
    print('  Position', li['label'], li['quantity'], li['price']['totalPrice'])
    if ziel:
        artwork(ctx, rolle, li, 500, 500, kontur=optionen.get('schnitt') == 'kontur')
    _, cart = req('GET', '/checkout/cart', None, ctx)
    errs = cart.get('errors') or {}
    errs = [e.get('message') for e in (errs.values() if isinstance(errs, dict) else errs)]
    if errs:
        print('  Hinweise im Warenkorb:', errs)
    _, order = req('POST', '/checkout/order', {'customerComment': KOMMENTAR.get(rolle, f'UMGEBUNG-TESTPHASE-{rolle}')}, ctx)
    print('  Bestellung', order.get('orderNumber'), order.get('amountTotal'))
    if ausgang:
        _, hp = req('POST', '/handle-payment', {'orderId': order['id'], 'finishUrl': '/checkout/finish', 'errorUrl': '/account/order'}, ctx)
        url = hp.get('redirectUrl')
        token = urllib.parse.parse_qs(urllib.parse.urlsplit(url).query).get('token', [None])[0] if url else None
        if not token:
            print('  Sandbox: keine Weiterleitung', json.dumps(hp)[:200]); return
        st, loc = storefront_get('/payment/finalize-transaction?' + urllib.parse.urlencode({'_sw_payment_token': token, 'ldSandboxOutcome': ausgang}))
        print('  Sandbox-Zahlung', ausgang, '→ HTTP', st, (loc or '')[:80])


if __name__ == '__main__':
    for r in sys.argv[1].split(','):
        main(r, '--write' in sys.argv)

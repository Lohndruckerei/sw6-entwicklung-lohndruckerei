"""Kleiner Admin-API-Helfer für LD-DEV (nur Testsystem). Zugang admin aus docker/zugaenge.md, nie ausgeben.

Aufruf: python3 -I api.py METHODE PFAD [JSON]   z. B.  python3 -I api.py POST /api/search/customer-group '{}'
Als Modul: from api import call
"""
import json
import re
import sys
import urllib.error
import urllib.request
from pathlib import Path

BASE = 'http://localhost'
ZUG = Path.home() / 'projekte/sw6-entwicklung-lohndruckerei/docker/zugaenge.md'
_TOKEN = None


def _login():
    global _TOKEN
    t = ZUG.read_text(encoding='utf-8')
    m = re.search(r'Administration \| http://ld-dev\.lan/admin \| `([^`]+)` / `([^`]+)`', t)
    body = {'grant_type': 'password', 'client_id': 'administration', 'scopes': 'write',
            'username': m.group(1), 'password': m.group(2)}
    _TOKEN = _raw('POST', '/api/oauth/token', body, auth=False)['access_token']


def _raw(method, path, body=None, auth=True):
    data = None if body is None else json.dumps(body).encode()
    req = urllib.request.Request(BASE + path, data=data, method=method)
    req.add_header('Content-Type', 'application/json')
    req.add_header('Accept', 'application/json')
    if auth:
        req.add_header('Authorization', 'Bearer ' + _TOKEN)
    try:
        with urllib.request.urlopen(req, timeout=300) as r:
            raw = r.read()
            return json.loads(raw) if raw else {'_status': r.status}
    except urllib.error.HTTPError as e:
        raw = e.read().decode(errors='replace')
        raise RuntimeError(f'{method} {path} -> {e.code}: {raw[:1500]}')


def call(method, path, body=None):
    if _TOKEN is None:
        _login()
    return _raw(method, path, body)


def search(entity, body=None):
    return call('POST', f'/api/search/{entity}', body or {'limit': 500})['data']


if __name__ == '__main__':
    m, p = sys.argv[1], sys.argv[2]
    b = json.loads(sys.argv[3]) if len(sys.argv) > 3 else None
    print(json.dumps(call(m, p, b), ensure_ascii=False, indent=1)[:20000])

#!/usr/bin/env python3
"""Claude-Sitzungen auf LD-DEV live mitlesen (nur lesen).

Liest neue Zeilen aus den Verlaufsdateien ~/.claude/projects/*/*.jsonl und zeigt Texte von Benutzer und Claude
sowie die Beschreibung der Werkzeugaufrufe. Ohne Angabe alle Sitzungen, sonst nur Ordner, die den Suchbegriff enthalten.

Aufruf:  ~/projekte/sw6-entwicklung-lohndruckerei/docker/mitlesen.py [suchbegriff, z. B. ordo]
Ende mit Strg-C.
"""
import glob, json, os, sys, time, textwrap

BASIS = os.path.expanduser("~/.claude/projects")
FILTER = (sys.argv[1] if len(sys.argv) > 1 else "").lower()
BREITE = 160
FARBE = {"user": "\033[36m", "assistant": "\033[33m", "tool": "\033[90m"}
AUS = "\033[0m"
pos = {}


def kurzname(pfad):
    ordner = os.path.basename(os.path.dirname(pfad))
    ordner = ordner.replace("-home-claude-ai-projekte-", "").replace("sw6-entwicklung-lohndruckerei-", "")
    ordner = ordner.replace("--claude-worktrees-", "/")
    return "Hauptordner (Umgebung u. a.)" if ordner == "sw6-entwicklung-lohndruckerei" else ordner


def zeige(name, rolle, text):
    text = " ".join(text.split())
    if not text:
        return
    if len(text) > 600:
        text = text[:600] + " …"
    kopf = f"{time.strftime('%H:%M:%S')} {name:<28} "
    zeilen = textwrap.wrap(text, BREITE - len(kopf)) or [""]
    print(FARBE.get(rolle, "") + kopf + zeilen[0])
    for z in zeilen[1:]:
        print(" " * len(kopf) + z)
    print(AUS, end="", flush=True)


def verarbeite(name, zeile):
    try:
        e = json.loads(zeile)
    except ValueError:
        return
    if e.get("isSidechain") or e.get("isMeta"):
        return
    typ = e.get("type")
    if typ not in ("user", "assistant"):
        return
    inhalt = (e.get("message") or {}).get("content")
    if isinstance(inhalt, str):
        if not inhalt.startswith("<"):
            zeige(name, typ, inhalt)
        return
    for teil in inhalt or []:
        art = teil.get("type")
        if art == "text" and not teil.get("text", "").startswith("<"):
            zeige(name, typ, teil["text"])
        elif art == "tool_use":
            eingabe = teil.get("input") or {}
            beschr = eingabe.get("description") or eingabe.get("file_path") or eingabe.get("command") or ""
            zeige(name, "tool", f"[{teil.get('name')}] {beschr}")


def main():
    print(f"Mitlesen gestartet{' (Filter: ' + FILTER + ')' if FILTER else ''}. Ende mit Strg-C.\n")
    erster = True
    while True:
        for pfad in glob.glob(os.path.join(BASIS, "*", "*.jsonl")):
            name = kurzname(pfad)
            if FILTER and FILTER not in name.lower():
                continue
            try:
                groesse = os.path.getsize(pfad)
            except OSError:
                continue
            if pfad not in pos:
                pos[pfad] = groesse if erster else 0
            if groesse <= pos[pfad]:
                continue
            with open(pfad, encoding="utf-8", errors="replace") as f:
                f.seek(pos[pfad])
                while True:
                    zeile = f.readline()
                    if not zeile.endswith("\n"):
                        break
                    verarbeite(name, zeile)
                    pos[pfad] = f.tell()
        erster = False
        time.sleep(2)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        print("\nbeendet")

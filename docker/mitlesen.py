#!/usr/bin/env python3
"""Claude-Sitzungen auf LD-DEV live mitlesen (nur lesen).

Liest neue Zeilen aus den Verlaufsdateien ~/.claude/projects/*/*.jsonl und zeigt Texte von Benutzer und Claude
sowie die Beschreibung der Werkzeugaufrufe. Ohne Angabe alle Sitzungen, sonst nur Ordner, die den Suchbegriff enthalten.

Aufruf:  ~/projekte/sw6-entwicklung-lohndruckerei/docker/mitlesen.py [--befehle] [suchbegriff, z. B. ordo]
         --befehle: nur die Befehle, die Claude Code ausführt (Bash-Befehl, Datei, Werkzeug), ohne Gesprächstext
Ende mit Strg-C.
"""
import glob, json, os, sys, time, textwrap

BASIS = os.path.expanduser("~/.claude/projects")
BEFEHLE = "--befehle" in sys.argv
ARGS = [a for a in sys.argv[1:] if a != "--befehle"]
FILTER = (ARGS[0] if ARGS else "").lower()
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
    grenze = 2000 if BEFEHLE else 600
    if BEFEHLE:  # Befehle mit ihren Zeilenumbrüchen zeigen
        text = text.strip()
    else:
        text = " ".join(text.split())
    if not text:
        return
    if len(text) > grenze:
        text = text[:grenze] + " …"
    kopf = f"{time.strftime('%H:%M:%S')} {name:<28} "
    zeilen = [w for z in text.splitlines() for w in (textwrap.wrap(z, BREITE - len(kopf)) or [""])] or [""]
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
    if typ not in ("user", "assistant") or (BEFEHLE and typ != "assistant"):
        return
    inhalt = (e.get("message") or {}).get("content")
    if isinstance(inhalt, str):
        if not BEFEHLE and not inhalt.startswith("<"):
            zeige(name, typ, inhalt)
        return
    for teil in inhalt or []:
        art = teil.get("type")
        if art == "text" and not BEFEHLE and not teil.get("text", "").startswith("<"):
            zeige(name, typ, teil["text"])
        elif art == "tool_use":
            eingabe = teil.get("input") or {}
            werkzeug = teil.get("name", "")
            if BEFEHLE:
                # der tatsächlich gesendete Befehl bzw. das Ziel des Werkzeugs
                ziel = (eingabe.get("command") or eingabe.get("file_path") or eingabe.get("pattern")
                        or eingabe.get("url") or eingabe.get("query") or json.dumps(eingabe, ensure_ascii=False))
                zeige(name, "tool", f"[{werkzeug.replace('mcp__', '')}] {ziel}")
            else:
                beschr = eingabe.get("description") or eingabe.get("file_path") or eingabe.get("command") or ""
                zeige(name, "tool", f"[{werkzeug}] {beschr}")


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

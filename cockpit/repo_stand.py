#!/usr/bin/env python3
"""Git-Stand aller Plugin-Repos als JSON (für das Plugin-Cockpit).

Aufruf auf LD-DEV:  python3 ~/projekte/sw6-entwicklung-lohndruckerei/cockpit/repo_stand.py
Gibt je Plugin aus: Commit-Anzahl, Branch, ungesicherte Änderungen, letzter Commit,
die letzten 6 Commits und die Version aus composer.json. Liest nur, ändert nichts.
"""
import json
import pathlib
import subprocess

ROOT = pathlib.Path(__file__).resolve().parent.parent


def git(repo, *args):
    r = subprocess.run(["git", "-C", str(repo), *args], capture_output=True, text=True)
    return r.stdout.strip() if r.returncode == 0 else ""


def stand(repo):
    commits = []
    for line in git(repo, "log", "-6", "--format=%h%x09%aI%x09%s").splitlines():
        h, d, s = line.split("\t", 2)
        commits.append({"h": h, "d": d, "s": s})
    version = ""
    composer = repo / "composer.json"
    if composer.exists():
        try:
            version = json.loads(composer.read_text()).get("version", "")
        except ValueError:
            pass
    if not version:
        v = repo / "VERSION"
        version = v.read_text().strip() if v.exists() else ""
    return {
        "commitAnzahl": int(git(repo, "rev-list", "--count", "HEAD") or 0),
        "branch": git(repo, "branch", "--show-current"),
        "offeneAenderungen": len([l for l in git(repo, "status", "--porcelain").splitlines() if l]),
        "letzterCommit": commits[0]["d"] if commits else "",
        "commits": commits,
        "version": version,
    }


def main():
    out = {}
    for repo in sorted(ROOT.iterdir()):
        if repo.is_dir() and (repo.name.startswith("sw6-") or repo.name == "ld-admin-design") and (repo / ".git").exists():
            out[repo.name] = stand(repo)
    print(json.dumps(out, ensure_ascii=False, indent=1))


if __name__ == "__main__":
    main()

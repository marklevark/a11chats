#!/usr/bin/env python3
"""Vergleicht die Versionen in docker-compose.yml mit den neuesten von Synapse und den Bridges.

  upstream.py         zeigt, was es Neues gibt
  upstream.py apply   trägt die neuen Versionen in docker-compose.yml ein

Die beiden folgenden ruft nur .github/workflows/upstream.yml auf:
  upstream.py ci      gibt die Funde an die nächsten Schritte weiter
  upstream.py report  meldet sie als Issue, UPDATES und RESULT kommen aus der Umgebung
"""

import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime
from pathlib import Path

COMPOSE = Path(__file__).resolve().parent.parent / "docker-compose.yml"
# Postgres und Caddy haben keine feste Unterversion und kommen mit jedem Server-Update neu
IMAGE = re.compile(r"^( +image: )((?:ghcr\.io/element-hq|dock\.mau\.dev/mautrix)/([a-z]+)):(\S+)$", re.M)
VERSION = re.compile(r"^((?:[a-z]+-)?)(v[0-9]+(?:\.[0-9]+)+)$")
# So lange darf ein Image nach der Ankündigung auf sich warten lassen
PATIENCE = 3 * 24 * 60 * 60


def get(url, headers=None, method="GET"):
    request = urllib.request.Request(url, headers={"User-Agent": "upstream-check", **(headers or {})}, method=method)
    return urllib.request.urlopen(request, timeout=30)


def number(version):
    return tuple(int(n) for n in version.removeprefix("v").split("."))


def latest(repo):
    """Neueste fertige Version auf GitHub und ihr Alter in Sekunden."""
    token = os.environ.get("GH_TOKEN")
    headers = {"Accept": "application/vnd.github+json", **({"Authorization": f"Bearer {token}"} if token else {})}
    with get(f"https://api.github.com/repos/{repo}/releases/latest", headers) as r:
        release = json.load(r)
    age = time.time() - datetime.fromisoformat(release["published_at"].replace("Z", "+00:00")).timestamp()
    return release["tag_name"], age


def exists(image, tag):
    """Lässt sich das Image schon laden? Beide Anbieter verlangen dafür ein Token, das jeder bekommt."""
    host, name = image.split("/", 1)
    url = f"https://{host}/v2/{name}/manifests/{tag}"
    accept = {"Accept": "application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.list.v2+json, "
                        "application/vnd.oci.image.manifest.v1+json, application/vnd.docker.distribution.manifest.v2+json"}
    try:
        get(url, accept, "HEAD").close()
        return True
    except urllib.error.HTTPError as e:
        if e.code != 401:
            raise
        ask = dict(re.findall(r'(\w+)="([^"]*)"', e.headers["WWW-Authenticate"]))
    with get(f"{ask['realm']}?service={ask['service']}&scope=repository:{name}:pull") as r:
        token = json.load(r)["token"]
    try:
        get(url, {**accept, "Authorization": f"Bearer {token}"}, "HEAD").close()
        return True
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return False
        raise


def find(text):
    updates, seen = [], {}
    for _, image, name, tag in IMAGE.findall(text):
        repo = f"element-hq/{name}" if name == "synapse" else f"mautrix/{name}"
        if repo not in seen:
            seen[repo] = latest(repo)
        new, age = seen[repo]
        if not VERSION.match(new):
            raise SystemExit(f"{repo}: Version {new!r} nicht verstanden")
        match = VERSION.match(tag)
        if match:
            prefix, old = match.groups()
            if number(new) <= number(old):
                continue
        else:
            # Die Vorabversion von Discord hat keine Nummer. Fertig ist sie, sobald eine Version
            # nach dem Datum heißt wie bei den anderen Bridges, etwa v0.2701.0.
            prefix, old = "", tag
            if number(new)[1] < 1000:
                continue
        if not exists(image, prefix + new) and age < PATIENCE:
            print(f"{repo} {new}: Das Image gibt es noch nicht", file=sys.stderr)
            continue
        updates.append({"image": image, "repo": repo, "old": tag, "new": prefix + new, "release": new})
    return updates


def apply(text, updates):
    new = {(u["image"], u["old"]): u["new"] for u in updates}
    return IMAGE.sub(lambda m: f"{m[1]}{m[2]}:{new.get((m[2], m[4]), m[4])}", text)


def gh(*args, text=None):
    return subprocess.run(["gh", *args], input=text, check=True, stdout=subprocess.PIPE, text=True).stdout


def marker(updates):
    return "<!-- upstream: " + " ".join(sorted(f"{u['image']}:{u['new']}" for u in updates)) + " -->"


def issues():
    """Eigene Meldungen, neueste zuerst. Andere können hier auch Issues öffnen, deshalb zählt der Absender."""
    found = json.loads(gh("issue", "list", "--app", "github-actions", "--state", "all", "--limit", "100",
                          "--json", "number,state,body"))
    return [i for i in found if "<!-- upstream: " in i["body"]]


def ci():
    updates = find(COMPOSE.read_text())
    # Auch ein geschlossenes Issue zählt: So lässt sich eine Version bewusst auslassen
    known = any(marker(updates) in i["body"] for i in issues())
    test = bool(updates) and (not known or os.environ.get("GITHUB_EVENT_NAME") == "workflow_dispatch")
    with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as f:
        print(f"updates={json.dumps(updates)}", f"test={json.dumps(test)}", sep="\n", file=f)
    show(updates)


def report():
    updates, result = json.loads(os.environ["UPDATES"]), os.environ["RESULT"]
    run = "{GITHUB_SERVER_URL}/{GITHUB_REPOSITORY}/actions/runs/{GITHUB_RUN_ID}".format(**os.environ)
    mine = issues()
    issue = next((i for i in mine if i["state"] == "OPEN"), None)
    if not updates:
        if issue:
            gh("issue", "close", str(issue["number"]), "--comment", "All versions are up to date again.")
        return
    if result == "skipped":
        return
    verdict = {
        "success": f"✅ The server test passed with the new versions ([log]({run})).",
        "failure": f"❌ The server test failed with the new versions ([log]({run})).",
    }.get(result, f"⚠️ The server test didn't finish ([log]({run})).")
    rows = "\n".join(
        f"| {u['image'].split('/', 1)[1]} | {u['old']} | {u['new']} "
        f"| [Changes](https://github.com/{u['repo']}/releases/tag/{u['release']}) |" for u in updates)
    body = f"""{marker(updates)}
There are new versions of the programs the server runs on.

| Image | Now | New | |
|---|---|---|---|
{rows}

{verdict}

To update:
1. Read the changes. The test uses empty data and can't sign in to any network.
2. Run `python3 scripts/upstream.py apply`, commit and push.
3. Publish a release. Servers only get the new versions with it.

This issue closes itself once everything is up to date. To skip these versions, close it by hand.
"""
    title = "Update " + ", ".join(dict.fromkeys(u["repo"].split("/")[1].capitalize() for u in updates))
    if issue:
        gh("issue", "edit", str(issue["number"]), "--title", title, "--body-file", "-", text=body)
        # Nur ein Kommentar löst wieder eine Benachrichtigung aus
        gh("issue", "comment", str(issue["number"]), "--body", f"Updated with the latest versions. {verdict}")
    else:
        gh("issue", "create", "--title", title, "--body-file", "-",
           "--assignee", os.environ["GITHUB_REPOSITORY_OWNER"], text=body)


def show(updates):
    for u in updates:
        print(f"{u['image']}: {u['old']} -> {u['new']}  https://github.com/{u['repo']}/releases/tag/{u['release']}")
    if not updates:
        print("Alles aktuell")


def main():
    match sys.argv[1:]:
        case []:
            show(find(COMPOSE.read_text()))
        case ["apply"]:
            text = COMPOSE.read_text()
            updates = json.loads(os.environ["UPDATES"]) if os.environ.get("UPDATES") else find(text)
            COMPOSE.write_text(apply(text, updates))
            show(updates)
        case ["ci"]:
            ci()
        case ["report"]:
            report()
        case _:
            sys.exit(__doc__)


main()

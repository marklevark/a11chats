#!/usr/bin/env python3
"""Startet den ganzen Server mit leeren Daten und prüft, was A11Chats von Synapse und den Bridges braucht.

Läuft in einem eigenen Ordner und Docker-Projekt neben einer echten Installation und räumt danach auf.
Mit --keep bleibt der Server zum Nachsehen stehen. Ein Netzwerk verbinden kann der Test nicht.
"""

import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import traceback
import urllib.error
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SERVER, OWNER, PASSWORD = "chat.example.org", "alice", "nur-fuer-den-test"
USER = f"@{OWNER}:{SERVER}"
PORT = 18480
URL = f"http://127.0.0.1:{PORT}"
NETWORKS = ("whatsapp", "signal", "gmessages", "instagram", "linkedin", "facebook", "telegram", "discord")

# Die Bridges schreiben ihre Einstellungen beim Start um und lassen dabei weg, was sie nicht kennen.
# Wird eine umbenannt, fiele das sonst nicht auf. Die Werte setzt scripts/setup.sh.
SETTINGS = {
    "encryption.allow": True,
    "encryption.default": True,
    "encryption.require": True,
    "encryption.self_sign": True,
    "matrix.federate_rooms": False,
    "matrix.message_status_events": True,
    "backfill.enabled": True,
    "provisioning.allow_matrix_auth": True,
    "bridge.split_portals": True,
    "bridge.cleanup_on_logout.enabled": True,
    "bridge.cleanup_on_logout.manual.private": "delete",
    "bridge.cleanup_on_logout.manual.shared_no_users": "delete",
}
NETWORK_SETTINGS = {
    "whatsapp": {
        "backfill.max_initial_messages": 50000,
        "network.history_sync.request_full_sync": True,
        "network.history_sync.full_sync_config.days_limit": 3650,
        "network.history_sync.full_sync_config.size_mb_limit": 20000,
        "network.history_sync.full_sync_config.storage_quota_mb": 20000,
    },
    "gmessages": {"backfill.max_initial_messages": 500},
    "facebook": {"network.e2ee_backfill": True},
    "telegram": {
        "network.api_id": 12345,
        "network.device_info.device_model": "A11Chats",
        "network.sync.update_limit": 200,
        "network.sync.create_limit": 200,
        "network.animated_sticker.target": "webp",
        "network.animated_sticker.convert_from_webm": True,
        "network.extev_polls": True,
    },
    "discord": {
        "backfill.max_initial_messages": 100,
        "network.guilds.guild_avatars_in_rooms": True,
        "network.extev_polls": True,
    },
}

# Läuft im Container von Synapse und liest die Datenbanken der Bridges wie die Erweiterung selbst.
# Die übergeht Fehler, damit die App weiterläuft. Hier sollen sie auffallen.
READ_IMPORT = """
import sys, psycopg2, yaml
from a11_import_status import read
args = yaml.safe_load(open("/data/homeserver.yaml"))["database"]["args"]
connect = lambda name: psycopg2.connect(dbname=name, user=args["user"], password=args["password"], host=args["host"])
print(read(connect, sys.argv[1], 100))
"""
# Der Proxy lässt Push-Meldungen nicht durch, deshalb auch das im Container
NOTIFY = """
import sys, urllib.error, urllib.request
request = urllib.request.Request("http://127.0.0.1:8008/_matrix/push/v1/notify", sys.argv[1].encode(),
                                 {"Content-Type": "application/json"})
try:
    print(urllib.request.urlopen(request, timeout=30).status)
except urllib.error.HTTPError as e:
    print(e.code)
"""


def run(*args, text=None, quiet=True):
    done = subprocess.run(args, input=text, text=True, stdout=subprocess.PIPE if quiet else None)
    if done.returncode:
        raise AssertionError(f"{' '.join(args[:6])} endet mit {done.returncode}: {(done.stdout or '').strip()}")
    return (done.stdout or "").strip()


def compose(*args, **options):
    return run("docker", "compose", *args, **options)


def call(method, path, token=None, body=None, query=None):
    """Liefert Status und Antwort, auch bei Fehlern."""
    url = URL + path + (f"?{urllib.parse.urlencode(query)}" if query else "")
    headers = {"Host": SERVER, "Content-Type": "application/json", **({"Authorization": f"Bearer {token}"} if token else {})}
    data = None if body is None else json.dumps(body).encode()
    try:
        with urllib.request.urlopen(urllib.request.Request(url, data, headers, method=method), timeout=30) as r:
            status, raw = r.status, r.read()
    except urllib.error.HTTPError as e:
        status, raw = e.code, e.read()
    try:
        return status, json.loads(raw)
    except ValueError:
        return status, raw[:200]


def ok(method, path, token=None, body=None, query=None, status=200):
    got, answer = call(method, path, token, body, query)
    assert got == status, f"{method} {path}: {got} statt {status}: {answer}"
    return answer


def until(check, seconds, pause=2):
    """Wiederholt eine Prüfung, bis sie klappt oder die Zeit um ist."""
    end = time.monotonic() + seconds
    while True:
        try:
            return check()
        except (AssertionError, OSError):
            if time.monotonic() > end:
                raise
        time.sleep(pause)


def quote(value):
    return urllib.parse.quote(value, safe="")


# Vorbereitung


def install(home):
    """Baut denselben Ordner wie das Server-Paket und richtet ihn mit den echten Skripten ein."""
    for part in ("config", "scripts"):
        shutil.copytree(ROOT / part, home / part, ignore=shutil.ignore_patterns("__pycache__"))
    shutil.copy(ROOT / "docker-compose.yml", home)
    (home / "web").mkdir()
    (home / "web/index.html").write_text("web-app")
    (home / "VERSION").write_text("1.2.3\n")
    (home / ".env").write_text(f"""PROJECT_NAME=a11chats-test
SERVER_NAME={SERVER}
OWNER={OWNER}
DATA_DIR=./data
BACKUP_DIR=./backup
HTTP_BIND=127.0.0.1:{PORT}
COMPOSE_PROFILES=telegram,discord
A11_UID={os.getuid()}
A11_GID={os.getgid()}
""")
    # Erfundene Zugänge, damit auch die freiwilligen Teile laufen
    data = home / "data"
    (data / "secrets").mkdir(parents=True)
    (data / "synapse").mkdir()
    (data / "secrets/telegram_api").write_text(f"12345\n{'0' * 32}\n")
    (data / "update.on").touch()
    key = run("openssl", "genpkey", "-algorithm", "RSA", "-pkeyopt", "rsa_keygen_bits:2048")
    (data / "synapse/push.json").write_text(json.dumps({
        "app": {"project": "test", "sender": "1", "app": "1:1:android:1", "key": "test"},
        "account": {"project_id": "test", "client_email": "test@example.org", "private_key": key,
                    "token_uri": "http://127.0.0.1:1/token"},
    }))
    compose("pull", "--quiet", quiet=False)
    run("scripts/setup.sh", "--unencrypted", quiet=False)
    run("scripts/create-user.sh", "--stdin", text=PASSWORD + "\n", quiet=False)


def login():
    # Wie DerivedKeys in app/lib/core/account.dart
    key = hashlib.pbkdf2_hmac("sha512", PASSWORD.encode(), f"a11chats/login/{USER}".encode(), 600000, 32).hex()
    return ok("POST", "/_matrix/client/v3/login", body={
        "type": "m.login.password", "identifier": {"type": "m.id.user", "user": OWNER}, "password": key})["access_token"]


def bot_token(network):
    return re.search(r"^as_token: *[\"']?([^\"'\s]+)", Path(f"data/{network}/registration.yaml").read_text(), re.M)[1]


def flows():
    """Anmeldewege je Netzwerk, wie sie die App kennt: einmal für Android, einmal für den Browser."""
    text = (ROOT / "app/lib/core/networks.dart").read_text()
    found = re.findall(r"NetworkStyle\(\s*'(\w+)',\s*'[^']+',\s*Color\(\w+\),\s*\[([^\]]*)\],\s*\[([^\]]*)\]", text)
    known = {name: [set(re.findall(r"'([^']+)'", part)) for part in parts] for name, *parts in found}
    assert set(known) == set(NETWORKS), f"networks.dart nicht verstanden: {sorted(known)}"
    return known


# Prüfungen


def check_running():
    """Alle Dienste laufen und starten nicht ständig neu."""
    time.sleep(20)
    for service in compose("config", "--services").split():
        container = compose("ps", "-q", service)
        assert container, f"{service} läuft nicht"
        state = run("docker", "inspect", "-f", "{{.State.Running}} {{.State.Restarting}} {{.RestartCount}}", container)
        assert state.startswith("true false") and (service == "postgres" or state.endswith(" 0")), f"{service}: {state}"


def check_proxy(token):
    """Verwaltung und Push-Meldungen sind von außen gesperrt, die Web-App ist da."""
    ok("GET", "/_synapse/admin/v1/server_version", token, status=404)
    ok("POST", "/_matrix/push/v1/notify", body={}, status=404)
    status, page = call("GET", "/")
    assert (status, page) == (200, b"web-app"), f"Web-App: {status} {page}"


def check_extensions(token):
    """Backup, Update und Push antworten der App."""
    ok("GET", "/_synapse/client/a11chats/backup", status=401)
    assert ok("GET", "/_synapse/client/a11chats/backup", token)["on"] is False
    assert ok("GET", "/_synapse/client/a11chats/update", token)["installed"] == "1.2.3"
    assert ok("GET", "/_synapse/client/a11chats/push", token)["project"] == "test"
    # Für die Web-App ruft der Server nur öffentliche Adressen ab
    web = "/_synapse/client/a11chats/web"
    ok("POST", web, body={"url": "https://example.org/", "headers": {}}, status=401)
    for url, status in ("http://proxy:8080/", 400), ("file:///data/homeserver.yaml", 400), ("http://proxy/", 502):
        ok("POST", web, token, {"url": url, "headers": {}}, status=status)
    ok("GET", web, token, query={"z": 1, "x": 2, "y": 0}, status=400)
    assert ok("GET", "/_matrix/client/unstable/org.a11chats/import", token) == {"networks": {}, "accounts": True}


def check_push(token, room):
    """Kommt bis zu Google. Dort ist mit den erfundenen Zugängen Schluss, das ergibt 502 statt 500."""
    ok("POST", "/_matrix/client/v3/pushers/set", token, {
        "app_id": "org.a11chats.a11chats", "pushkey": "device", "kind": "http", "lang": "en",
        "app_display_name": "A11Chats", "device_display_name": "Test",
        "data": {"url": "http://127.0.0.1:8008/_matrix/push/v1/notify", "format": "event_id_only"}})
    ok("POST", "/_synapse/client/a11chats/push", token, {"device": "unbekannt"}, status=404)
    ok("POST", "/_synapse/client/a11chats/push", token, {"device": "device"}, status=502)
    device = {"app_id": "org.a11chats.a11chats", "pushkey": "device"}
    for devices, status in ([], "200"), ([device], "502"):
        body = json.dumps({"notification": {"event_id": "$x", "room_id": room, "devices": devices}})
        got = compose("exec", "-T", "synapse", "python", "-c", NOTIFY, body)
        assert got == status, f"Push-Meldung mit {len(devices)} Geräten: {got} statt {status}"


def check_planned(token, room):
    """Geplante Nachrichten anlegen, auflisten und löschen. Das ist in Matrix noch nicht endgültig festgelegt."""
    path = "/_matrix/client/unstable/org.matrix.msc4140/delayed_events"
    planned = ok("PUT", f"/_matrix/client/v3/rooms/{quote(room)}/send/m.room.message/plan", token,
                 {"msgtype": "m.text", "body": "später"}, {"org.matrix.msc4140.delay": 300 * 24 * 60 * 60 * 1000})["delay_id"]

    def listed():
        answer = ok("GET", path, token)
        return [e["delay_id"] for e in answer.get("delayed_events", answer.get("scheduled", []))]

    assert listed() == [planned], "Die geplante Nachricht fehlt in der Liste"
    ok("POST", f"{path}/{planned}", token, {"action": "cancel"})
    assert listed() == [], "Die geplante Nachricht wurde nicht gelöscht"


def check_delete(token, room, bot):
    """Eine Bridge darf ihre Chats auf einen Schlag löschen, sonst niemand."""
    assert ok("GET", "/_matrix/client/versions", token)["unstable_features"]["com.beeper.room_yeeting"] is True
    path = "/_matrix/client/unstable/com.beeper.yeet/rooms/{}/delete"
    ok("POST", path.format(quote(room)), token, {}, status=403)
    ok("POST", path.format(quote(f"!gibtesnicht:{SERVER}")), bot, {}, status=404)
    ok("POST", path.format(quote(room)), bot, {})
    assert room not in ok("GET", "/_matrix/client/v3/joined_rooms", token)["joined_rooms"], "Der Chat ist noch da"

    # Endgültig gelöscht wird erst nach einer Woche. Den Termin vorziehen, Synapse sieht jede Minute nach.
    def sql(text):
        return compose("exec", "-T", "postgres", "psql", "-U", "a11", "-d", "synapse", "-v", "ON_ERROR_STOP=1", "-tAc", text)

    assert int(sql(f"SELECT count(*) FROM events WHERE room_id = '{room}'")) > 0
    changed = sql(f"UPDATE scheduled_tasks SET timestamp = 0 WHERE resource_id = '{room}' AND status = 'scheduled'")
    assert changed == "UPDATE 1", f"Kein Termin zum Löschen: {changed}"

    def gone():
        left = sql(f"SELECT count(*) FROM events WHERE room_id = '{room}'")
        assert left == "0", f"Noch {left} Einträge des gelöschten Chats in der Datenbank"

    until(gone, 180, 5)


def check_bridge(token, network, known):
    """Die App erreicht die Bridge und kennt mindestens einen ihrer Anmeldewege."""
    path, query = f"/_a11/connect/{network}/v3", {"user_id": USER}
    until(lambda: ok("GET", f"{path}/whoami", token, query=query), 60)
    assert not ok("GET", f"{path}/whoami", token, query=query).get("logins")
    status, _ = call("GET", f"{path}/whoami", "falsch", query=query)
    assert status in (401, 403), f"Falsches Token ergibt {status}"
    offered = {f["id"] for f in ok("GET", f"{path}/login/flows", token, query=query)["flows"]}
    for place, wanted in zip(("Android", "Browser"), known):
        assert wanted & offered, f"{place}: Die App kennt {sorted(wanted)}, die Bridge bietet {sorted(offered)}"


def check_settings(network):
    """Die Bridge hat alle Einstellungen aus scripts/setup.sh übernommen."""
    config = json.loads(compose("exec", "-T", network, "yq", "-o=json", ".", "/data/config.yaml"))
    wrong = []
    for path, wanted in {**SETTINGS, **NETWORK_SETTINGS.get(network, {})}.items():
        value = config
        for part in path.split("."):
            value = value.get(part) if isinstance(value, dict) else None
        if value != wanted:
            wrong.append(f"{path} ist {value!r} statt {wanted!r}")
    assert not wrong, "; ".join(wrong)


def check_import(network):
    """Die Tabellen der Bridge sehen noch so aus, wie config/synapse/a11_import_status.py sie erwartet."""
    until(lambda: compose("exec", "-T", "synapse", "python", "-c", READ_IMPORT, network), 30)


def test():
    failed = []

    def check(name, function, *args):
        try:
            function(*args)
            print(f"ok      {name}\n", end="", flush=True)
        except Exception as e:
            failed.append(name)
            print(f"FEHLER  {name}: {e if isinstance(e, AssertionError) else traceback.format_exc()}\n", end="", flush=True)

    known, token, bot = flows(), login(), bot_token("whatsapp")
    room = ok("POST", "/_matrix/client/v3/createRoom", bot, {"invite": [USER], "preset": "private_chat"})["room_id"]
    ok("POST", f"/_matrix/client/v3/join/{quote(room)}", token, {})

    def chat():
        # Der Reihe nach, weil am Ende der gemeinsame Chat weg ist
        check("Push", check_push, token, room)
        check("Geplante Nachrichten", check_planned, token, room)
        check("Chats löschen", check_delete, token, room, bot)

    def bridge(network):
        check(f"{network}: Verbindung zur App", check_bridge, token, network, known[network])
        check(f"{network}: Einstellungen", check_settings, network)
        check(f"{network}: Fortschritt beim Laden", check_import, network)

    # Gleichzeitig, denn das endgültige Löschen dauert allein schon eine Minute
    with ThreadPoolExecutor(6) as pool:
        jobs = [pool.submit(chat), pool.submit(check, "Dienste laufen", check_running),
                pool.submit(check, "Proxy", check_proxy, token), pool.submit(check, "Erweiterungen", check_extensions, token),
                *(pool.submit(bridge, network) for network in NETWORKS)]
    for job in jobs:
        job.result()
    return failed


def main():
    # Unterordner von /tmp gehören nur dem eigenen Benutzer, Docker selbst darf trotzdem hinein
    home = Path(tempfile.mkdtemp(prefix="a11chats-test-"))
    os.chdir(home)
    failed = ["Start"]
    try:
        install(home)
        failed = test()
    finally:
        if failed:
            subprocess.run(["docker", "compose", "logs", "--no-color", "--tail", "60"])
        if "--keep" in sys.argv:
            print(f"Der Server läuft weiter in {home}")
        else:
            # Die Dateien der Datenbank gehören einem anderen Benutzer
            subprocess.run(["docker", "compose", "stop", "--timeout", "5"])
            subprocess.run(["docker", "compose", "run", "--rm", "--no-deps", "--entrypoint", "find", "postgres",
                            "/var/lib/postgresql/data", "-mindepth", "1", "-delete"], stdout=subprocess.DEVNULL)
            subprocess.run(["docker", "compose", "down", "--volumes", "--timeout", "5"])
            os.chdir(ROOT)
            shutil.rmtree(home, ignore_errors=True)
    if failed:
        sys.exit("Fehlgeschlagen: " + ", ".join(failed))
    print("Alles in Ordnung")


if __name__ == "__main__":
    main()

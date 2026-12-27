#!/usr/bin/env bash
# Benachrichtigungen über Google (FCM), freiwillig. Google bekommt nur ein leeres Wecksignal.
#   push.sh on google-services.json dienstkonto.json   einschalten, beide Dateien kommen aus Firebase
#   push.sh off                                        ausschalten, die App hält die Verbindung wieder selbst
#   push.sh status
# Anleitung: docs/server.de.md, Abschnitt „Push über Google“
. "$(dirname "$0")/lib.sh"
file=$DATA_DIR/synapse/push.json
case "${1:-status}" in
  on)
    [ $# -eq 3 ] || die "Usage: scripts/push.sh on google-services.json service-account.json" "Aufruf: scripts/push.sh on google-services.json dienstkonto.json"
    [ -d "$DATA_DIR/synapse" ] || die "Run install.sh first" "Zuerst install.sh ausführen"
    for f in "$2" "$3"; do [ -r "$f" ] || die "$f is missing or not readable. Please give the full path" "$f fehlt oder ist nicht lesbar. Bitte den vollen Pfad angeben"; done
    umask 077
    python3 - "$2" "$3" "$(msg en de)" > "$file.neu" <<'P' || { rm -f "$file.neu"; exit 1; }
import json, sys

PACKAGE = "org.a11chats.a11chats"

def stop(english, german):
    sys.exit(f"Fehler: {german}" if sys.argv[3] == "de" else f"Error: {english}")

def load(path):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except ValueError:
        stop(f"{path} is not a JSON file", f"{path} ist keine JSON-Datei")

app, account = load(sys.argv[1]), load(sys.argv[2])
if "client" in account and "private_key" in app:
    app, account = account, app
if "client" not in app:
    stop("The google-services.json is missing", "Die google-services.json fehlt")
if account.get("type") != "service_account" or "private_key" not in account:
    stop("The key file of the service account is missing", "Die Schlüsseldatei des Dienstkontos fehlt")
info = app["project_info"]
if info["project_id"] != account["project_id"]:
    stop("The two files belong to different Firebase projects", "Die beiden Dateien gehören zu verschiedenen Firebase-Projekten")
client = next((c for c in app["client"]
               if c["client_info"].get("android_client_info", {}).get("package_name") == PACKAGE), None)
if client is None:
    stop(f"The Firebase project has no Android app with the package name {PACKAGE}",
         f"Im Firebase-Projekt fehlt eine Android-App mit dem Paketnamen {PACKAGE}")
json.dump({
    "app": {
        "project": info["project_id"],
        "sender": info["project_number"],
        "app": client["client_info"]["mobilesdk_app_id"],
        "key": client["api_key"][0]["current_key"],
    },
    "account": {k: account[k] for k in ("project_id", "client_email", "private_key", "token_uri")},
}, sys.stdout)
P
    mv "$file.neu" "$file"
    scripts/setup.sh
    msg "Push via Google is on. The app switches over the next time you open it.
Now delete the key file of the service account, a copy is kept in the encrypted volume: $3" \
      "Push über Google ist an. Die App stellt sich beim nächsten Öffnen um.
Die Schlüsseldatei des Dienstkontos jetzt löschen, eine Kopie liegt im verschlüsselten Speicher: $3"
    ;;
  off)
    rm -f "$file"
    scripts/setup.sh
    msg "Push via Google is off." "Push über Google ist aus."
    ;;
  status) if [ -s "$file" ]; then msg on an; else msg off aus; fi ;;
  *) die "Usage: scripts/push.sh on|off|status" "Aufruf: scripts/push.sh on|off|status" ;;
esac

#!/usr/bin/env bash
# Aktualisiert den Server auf die neueste veröffentlichte Version. Chats, Medien und Schlüssel bleiben.
#   update.sh on       Knopf in der App einschalten
#   update.sh off      Knopf in der App ausschalten
#   update.sh now      jetzt von Hand aktualisieren
#   update.sh status
# Eingespielt wird nur, was zu config/release-signers passt und neuer ist als der jetzige Stand.
# Die App kann nur darum bitten: Sie legt über Synapse einen leeren Merker ab, den cron hier abholt.
. "$(dirname "$0")/lib.sh"
work=.update                          # Programmdateien, neben der Installation
keep=$DATA_DIR/update                 # Datenbank von vor dem Update, im verschlüsselten Speicher
state=$DATA_DIR/synapse/update.json
request=$DATA_DIR/synapse/update.request
source=${UPDATE_URL:-https://api.github.com/repos/tp-97/a11chats/releases/latest}
parts=(config scripts web docker-compose.yml compose.tunnel.yml install.sh .env.example README.md LICENSE VERSION)
version= broken=

current() {
  if [ -s VERSION ]; then head -n1 VERSION
  elif [ -f app/pubspec.yaml ]; then sed -n 's/^version: *\([0-9.]*\).*/\1/p' app/pubspec.yaml
  else echo 0.0.0; fi
}
newer() { [ "$1" != "$2" ] && [ "$(printf '%s\n' "$1" "$2" | sort -V | tail -n1)" = "$1" ]; }
postgres_major() { sed -n 's/^ *image: *postgres:\([0-9]*\).*/\1/p' "$1"; }
line() { echo "* * * * * $(pwd)/scripts/update.sh poll"; }
cron() {
  local rest; rest=$(crontab -l 2>/dev/null | grep -vF "$(pwd)/scripts/update.sh" || true)
  printf '%s\n' "$rest" ${1:+"$1"} | sed '/^$/d' | crontab -
}
backup_ready() { [ -s "$DATA_DIR/secrets/backup_password" ] && [ -n "${BACKUP_DIR:-}" ] && [ -e "$BACKUP_DIR/config" ]; }

# Stand für die App. Die Texte dazu stehen dort. Umbenennen statt Schreiben, damit nie ein halber
# Stand zu lesen ist und eine untergeschobene Verknüpfung nicht verfolgt wird.
say() {
  local new; new=$(mktemp "$state.XXXXXX")
  printf '{"phase":"%s","version":"%s","error":"%s","at":%s}\n' "$1" "$version" "${2:-}" "$(date +%s)" > "$new"
  mv -fT "$new" "$state"
  echo "$(date '+%F %R') $1 $version ${2:-}"
}
fail() { say failed "$1"; return 1; }
# Abbruch, bevor am Server etwas geändert wurde
refuse() { clean; fail "$1"; }

setup() { if mountpoint -q "$DATA_DIR"; then scripts/setup.sh; else scripts/setup.sh --unencrypted; fi; }
others() { docker compose config --services | grep -vxE 'postgres|proxy'; }
# shellcheck disable=SC2046
stop_others() { docker compose stop $(others); }

# Laufen alle Dienste und starten nicht ständig neu? Was vorher schon nicht lief, zählt nicht.
healthy() {
  local s id try
  for try in 1 2 3; do
    sleep "${UPDATE_WAIT:-10}"
    for s in $(docker compose config --services); do
      [[ " $broken " != *" $s "* ]] || continue
      id=$(docker compose ps -q "$s")
      [ -n "$id" ] && [ "$(docker inspect -f '{{.State.Running}} {{.State.Restarting}}' "$id")" = "true false" ] ||
        { msg "$s is not running" "$s läuft nicht"; return 1; }
      [ "$s" = postgres ] || [ "$(docker inspect -f '{{.RestartCount}}' "$id")" = 0 ] || { msg "$s keeps restarting" "$s startet ständig neu"; return 1; }
    done
  done
}

clean() { rm -rf "${work:?}/old" "${work:?}/new" "${work:?}/trash" "${work:?}/back" "${work:?}/download" "${keep:?}"; }

fetch() {
  local info tar_url sig_url
  rm -rf "${work:?}/new" "${work:?}/download"; mkdir -p "$work/new" "$work/download"
  info=$(curl -fsSL --max-time 30 "$source" | python3 -c '
import json, sys
files = {f["name"]: f["browser_download_url"] for f in json.load(sys.stdin)["assets"]}
name = next((n for n in files if n.endswith("-server.tar.gz")), None)
if name is None or name + ".sig" not in files:
    sys.exit(sys.argv[1])
print(files[name], files[name + ".sig"])' "$(msg "The latest version has no server package" "In der neuesten Version ist kein Paket für den Server")") || return 1
  read -r tar_url sig_url <<<"$info"
  curl -fsSL --max-time 900 --max-filesize 500M -o "$work/download/server.tar.gz" "$tar_url" &&
    curl -fsSL --max-time 30 --max-filesize 100K -o "$work/download/server.sig" "$sig_url"
}

verify() {
  ssh-keygen -Y verify -f config/release-signers -I a11chats -n a11chats-server \
    -s "$work/download/server.sig" < "$work/download/server.tar.gz" >/dev/null || return 1
  # Erst nach der Prüfung auspacken
  tar -xzf "$work/download/server.tar.gz" -C "$work/new" --no-same-owner || return 1
  version=$(head -n1 "$work/new/VERSION") && [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
}

space() {
  local db
  db=$(docker compose exec -T postgres psql -U a11 -d postgres -tAc 'SELECT (sum(pg_database_size(oid)) / 1024)::bigint FROM pg_database') || return 1
  [ "$(df -Pk "$DATA_DIR" | awk 'NR==2 {print $4}')" -gt $((db * 2 + 1048576)) ] &&
    [ "$(df -Pk . | awk 'NR==2 {print $4}')" -gt $((db * 2 + 3145728)) ]
}

pull() {
  local f files=() list=${COMPOSE_FILE:-docker-compose.yml}
  for f in ${list//:/ }; do
    if [ -e "$work/new/$f" ]; then files+=(-f "$work/new/$f"); else files+=(-f "$f"); fi
  done
  docker compose --project-directory . "${files[@]}" pull --quiet
}

databases() { docker compose exec -T postgres psql -U a11 -d postgres -tAc "SELECT datname FROM pg_database WHERE NOT datistemplate AND datname <> 'postgres'"; }

# Stand von vor dem Update. Synapse und Bridges sind dabei aus, es kommt also nichts mehr dazu.
save() {
  local db f list
  rm -rf "${keep:?}" "${work:?}/old"; mkdir -p "$work/old"; (umask 077; mkdir -p "$keep")
  list=$(databases) && [ -n "$list" ] || return 1
  for db in $list; do
    docker compose exec -T postgres pg_dump -U a11 -Fc -Z1 "$db" > "$keep/$db.dump" &&
      docker compose exec -T postgres pg_restore -l < "$keep/$db.dump" >/dev/null || return 1
  done
  # Die Bridges schreiben ihre Einstellungen beim Start auf den neuesten Stand um
  (cd "$DATA_DIR" && shopt -s nullglob && tar -cpf update/config.tar -- */*.yaml synapse/*.key synapse/push.jso[n]) || return 1
  for f in "${parts[@]}"; do [ ! -e "$f" ] || cp -a "$f" "$work/old/" || return 1; done
}

swap() {
  local f
  rm -rf "${work:?}/trash"; mkdir -p "$work/trash"
  for f in "${parts[@]}"; do
    [ -e "$work/new/$f" ] || continue
    [ ! -e "$f" ] || mv "$f" "$work/trash/" || return 1
    mv "$work/new/$f" "$f" || return 1
  done
}

# Alten Stand zurückholen. Die Datenbanken nur, wenn es ohne nicht geht: sonst wäre weg,
# was seit dem Neustart angekommen ist.
undo() {
  local f db
  msg "Restoring the previous version" "Der vorherige Stand wird zurückgeholt"
  # Auch Netzwerke anhalten, die erst mit der neuen Version dazukamen. Der alte Stand kennt sie nicht.
  stop_others || true
  for f in "${parts[@]}"; do
    rm -rf "${work:?}/back"
    [ ! -e "$work/old/$f" ] || cp -a "$work/old/$f" "$work/back" || return 1
    rm -rf "./${f:?}"
    [ ! -e "$work/back" ] || mv "$work/back" "$f" || return 1
  done
  stop_others || true
  tar -xpf "$keep/config.tar" -C "$DATA_DIR" || return 1
  if setup && healthy; then return 0; fi
  msg "Restoring the databases from before the update" "Die Datenbanken von vor dem Update werden zurückgeholt"
  stop_others || true
  docker compose up -d --wait postgres || return 1
  for f in "$keep"/*.dump; do
    db=$(basename "$f" .dump)
    docker compose exec -T postgres dropdb -U a11 --force --if-exists "$db" &&
      docker compose exec -T postgres createdb -U a11 -T template0 -E UTF8 -l C "$db" &&
      docker compose exec -T postgres pg_restore -U a11 --exit-on-error -d "$db" < "$f" || return 1
  done
  tar -xpf "$keep/config.tar" -C "$DATA_DIR" && setup && healthy
}

# Misslingt auch das Zurückholen, bleibt alles zum Nachsehen liegen und weitere Updates sind gesperrt.
finish_undo() {
  if undo; then
    rm -f "$work/active"; clean
    fail "$1"
  else
    mv -f "$work/active" "$work/broken"
    msg "The previous version is still in $(pwd)/$work/old and $keep. Once it is restored, delete $(pwd)/$work/broken." \
      "Der alte Stand liegt noch in $(pwd)/$work/old und $keep. Danach $(pwd)/$work/broken löschen."
    fail broken
  fi
}

update() {
  local s old
  version=
  [ ! -e "$work/broken" ] || { fail broken; return 1; }
  say checking
  fetch || { refuse offline; return 1; }
  verify || { version=; refuse signature; return 1; }
  old=$(current)
  if ! newer "$version" "$old"; then version=$old; say current; clean; return 0; fi
  [ "$(postgres_major docker-compose.yml)" = "$(postgres_major "$work/new/docker-compose.yml")" ] || { refuse manual; return 1; }
  backup_ready || { refuse nobackup; return 1; }
  space || { refuse space; return 1; }
  say downloading
  pull || { refuse offline; return 1; }
  say backup
  scripts/backup.sh run || { refuse backup; return 1; }

  say installing
  broken=
  for s in $(docker compose config --services); do
    docker compose ps --status running --services | grep -qx "$s" || broken+="$s "
  done
  if ! stop_others || ! save; then
    docker compose up -d --wait || true
    refuse failed; return 1
  fi
  echo "$version $broken" > "$work/active"
  if swap && setup && healthy; then
    rm -f "$work/active"; clean
    say "done"
  else
    finish_undo failed
  fi
}

lock() { mkdir -p "$work"; exec 8> "$work/lock"; flock -n 8; }

poll() {
  [ -d "$DATA_DIR/synapse" ] || return 0   # Speicher noch nicht offen
  lock || return 0
  exec >> "$DATA_DIR/update.log" 2>&1
  # Mitten im Update ausgegangen, etwa durch einen Stromausfall
  if [ -e "$work/active" ]; then
    docker info >/dev/null 2>&1 || return 0
    read -r version broken < "$work/active"
    finish_undo interrupted || true
  elif [ -f "$state" ] && grep -qE '"phase":"(checking|downloading|backup|installing)"' "$state"; then
    docker info >/dev/null 2>&1 || return 0
    docker compose up -d --wait || true
    fail interrupted || true
  fi
  [ -e "$request" ] || [ -L "$request" ] || return 0
  # Erst den neuen Stand melden, sonst sähe die App kurz das Ergebnis vom letzten Mal
  version=; say checking
  rm -f "$request"
  update
}

main() {
  local t
  case "${1:-status}" in
    on)
      [ -d "$DATA_DIR/synapse" ] || die "Run install.sh first" "Zuerst install.sh ausführen"
      for t in crontab curl ssh-keygen flock python3; do command -v "$t" >/dev/null || die "$t is missing" "$t fehlt"; done
      backup_ready || die "Updating from the app needs a backup. First run: scripts/backup.sh install" "Ohne Backup kein Update per App. Zuerst: scripts/backup.sh install"
      touch "$DATA_DIR/update.on"
      cron "$(line)"
      setup
      msg "The app now shows “Server update” under “Settings”." "In der App gibt es jetzt unter „Einstellungen“ den Punkt „Server-Update“."
      ;;
    off)
      rm -f "$DATA_DIR/update.on" "$request"
      cron
      setup
      msg "The server can now only be updated by hand." "Der Server lässt sich nur noch von Hand aktualisieren."
      ;;
    now)
      [ -d "$DATA_DIR/synapse" ] || die "Run install.sh first" "Zuerst install.sh ausführen"
      lock || die "An update is already running" "Es läuft schon ein Update"
      [ ! -e "$work/active" ] || die "An interrupted update has to be undone first: scripts/update.sh poll" "Ein unterbrochenes Update muss erst zurückgenommen werden: scripts/update.sh poll"
      update
      ;;
    poll) poll ;;
    status) echo "Version $(current), $(msg "button in the app" "Knopf in der App") $([ -e "$DATA_DIR/update.on" ] && msg on an || msg off aus)"; [ ! -f "$state" ] || cat "$state" ;;
    *) die "Usage: scripts/update.sh on|off|now|status" "Aufruf: scripts/update.sh on|off|now|status" ;;
  esac
}
# In einer Zeile, weil das Update auch diese Datei austauscht, während sie läuft
main "$@"; exit

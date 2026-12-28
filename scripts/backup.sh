#!/usr/bin/env bash
# Tägliches, verschlüsseltes Backup nach BACKUP_DIR (restic).
#   backup.sh install   einmal einrichten, danach läuft es jede Nacht
#   backup.sh run       jetzt sichern
#   backup.sh status    vorhandene Sicherungen anzeigen
#   backup.sh restore   die neueste Sicherung zurückholen
# Das Backup öffnet sich mit dem Notfall-Code der Installation.
. "$(dirname "$0")/lib.sh"
: "${BACKUP_DIR:?}"
image=restic/restic:0.20.0
parts=(secrets synapse whatsapp signal gmessages instagram linkedin facebook telegram discord)
pw="$DATA_DIR/secrets/backup_password"
uid=${A11_UID:-1000}; gid=${A11_GID:-1000}

restic() {
  docker run --rm --network none --user "$uid:$gid" --hostname a11chats \
    -e RESTIC_REPOSITORY=/backup -e RESTIC_PASSWORD_FILE=/data/secrets/backup_password -e RESTIC_CACHE_DIR=/tmp/cache \
    -v "$(realpath "$DATA_DIR"):/data" -v "$(realpath "$BACKUP_DIR"):/backup" "$image" "$@"
}

# Stand für die App, sie zeigt ihn über config/synapse/a11_backup.py an. Umbenennen statt Schreiben,
# damit nie ein halber Stand zu lesen ist und eine untergeschobene Verknüpfung nicht verfolgt wird.
state=$DATA_DIR/synapse/backup.json
say() {
  [ -d "$DATA_DIR/synapse" ] || return 0
  local new last now; now=$(date +%s)
  if [ "$1" = ok ]; then last=$now
  else last=$(sed -n 's/.*"last":\([0-9]*\).*/\1/p' "$state" 2>/dev/null || true); fi
  new=$(mktemp "$state.XXXXXX")
  printf '{"last":%s,"tried":%s,"ok":%s}\n' "${last:-0}" "$now" "$([ "$1" = ok ] && echo true || echo false)" > "$new"
  chmod 644 "$new" # mktemp gibt sonst nur dem eigenen Nutzer Zugriff
  mv -fT "$new" "$state"
}

ready() { [ -s "$pw" ] || die "The backup is not set up yet: scripts/backup.sh install" "Das Backup ist noch nicht eingerichtet: scripts/backup.sh install"; }

ask_code() {
  [ ! -s "$pw" ] || return 0
  local code
  read -rsp "$(msg "Recovery code (your input stays hidden): " "Notfall-Code (Eingabe bleibt unsichtbar): ")" code; echo
  [ -n "$code" ] || die "No code entered" "Kein Code eingegeben"
  # Ein Tippfehler hier würde das Backup später unlesbar machen, deshalb am Speicher prüfen
  if [ "${1:-}" = check ] && [ -e "${VAULT_FILE:-}" ]; then
    printf '%s' "$code" | PATH="$PATH:/usr/sbin" cryptsetup open --test-passphrase --type luks2 --key-file - "$VAULT_FILE" ||
      die "This code does not match the encrypted volume" "Dieser Code passt nicht zum verschlüsselten Speicher"
  fi
  (umask 077; printf '%s' "$code" > "$pw")
}

run() {
  ready
  exec 9> "$DATA_DIR/.backup.lock"; flock -n 9 || die "A backup is already running" "Es läuft schon ein Backup"
  trap 'say failed' EXIT
  mkdir -p "$DATA_DIR/dump"
  docker compose exec -T postgres pg_dumpall -U a11 --clean --if-exists > "$DATA_DIR/dump/all.sql.new"
  tail -n 5 "$DATA_DIR/dump/all.sql.new" | grep -q "dump complete" || die "The database was not backed up completely" "Die Datenbank wurde nicht vollständig gesichert"
  mv "$DATA_DIR/dump/all.sql.new" "$DATA_DIR/dump/all.sql"
  cp .env "$DATA_DIR/dump/env"
  local part there=()
  # Nicht jedes Netzwerk ist eingerichtet, und restic bricht bei fehlenden Ordnern ab
  for part in "${parts[@]}"; do [ ! -d "$DATA_DIR/$part" ] || there+=("/data/$part"); done
  restic backup --quiet --tag a11chats /data/dump "${there[@]}"
  restic forget --quiet --tag a11chats --keep-daily 7 --keep-weekly 4 --keep-monthly 6 --prune
  restic check --quiet
  trap - EXIT
  say ok || true
  echo "$(date '+%F %R') $(msg "Backup finished" "Backup fertig")"
}

install() {
  mountpoint -q "$DATA_DIR" || [ "${1:-}" = --unencrypted ] || die "The encrypted volume is not open" "Der verschlüsselte Speicher ist nicht offen"
  if ! mkdir -p "$BACKUP_DIR" 2>/dev/null || [ ! -w "$BACKUP_DIR" ]; then
    sudo mkdir -p "$BACKUP_DIR"; sudo chown "$uid:$gid" "$BACKUP_DIR"
  fi
  chmod 700 "$BACKUP_DIR"
  if [ "$(stat -c %d "$BACKUP_DIR")" = "$(stat -c %d .)" ]; then
    msg "NOTE: The backup is on the same disk as the data. A second disk is better:
change BACKUP_DIR in .env and run scripts/backup.sh install again." \
      "HINWEIS: Das Backup liegt auf derselben Festplatte wie die Daten. Besser ist eine
zweite: BACKUP_DIR in .env ändern und scripts/backup.sh install erneut starten."
  fi
  ask_code check
  [ -e "$BACKUP_DIR/config" ] || restic init --quiet
  run
  if [ "${1:-}" != --unencrypted ]; then
    command -v crontab >/dev/null || die "cron is missing. The first backup is done, please install cron for the daily backup" "cron fehlt. Das erste Backup ist fertig, für die tägliche Sicherung bitte cron installieren"
    local line="30 3 * * * $(pwd)/scripts/backup.sh run >> $(realpath "$DATA_DIR")/backup.log 2>&1"
    { crontab -l 2>/dev/null | grep -vF "$(pwd)/scripts/backup.sh" || true; echo "$line"; } | crontab -
    msg "From now on, a backup runs every night at 3:30." "Ab jetzt wird jede Nacht um 3:30 Uhr gesichert."
  fi
}

restore() {
  [ -e "$BACKUP_DIR/config" ] || die "There is no backup in $BACKUP_DIR" "In $BACKUP_DIR liegt kein Backup"
  mkdir -p "$DATA_DIR/secrets"
  # Nach einer Neuinstallation gilt dort ein neuer Code, die Sicherung hat noch den alten
  if [ -s "$pw" ] && ! restic cat config >/dev/null 2>&1; then mv "$pw" "$pw.neu"; fi
  ask_code
  restic snapshots --tag a11chats --latest 1 || { rm "$pw"; die "This code does not open the backup" "Das Backup lässt sich mit diesem Code nicht öffnen"; }
  read -rp "$(msg "Replace the data on this server with the backup? (yes/no) " "Den Stand dieses Servers durch die Sicherung ersetzen? (ja/nein) ")" yes
  [[ "$yes" =~ ^(yes|ja)$ ]] || die "Cancelled, nothing was changed" "Abgebrochen, nichts geändert"
  local new old part profiles
  new="$DATA_DIR/restore-$(date +%s)"; old="$DATA_DIR/vorher-$(date +%s)"
  mkdir -p "$new" "$old"
  restic restore latest --quiet --tag a11chats --target "/data/$(basename "$new")"
  [ -s "$new/data/dump/all.sql" ] || die "The backup is incomplete, nothing was changed" "Die Sicherung ist unvollständig, nichts geändert"
  docker compose stop
  docker compose up -d --wait postgres
  # Meldungen zum eigenen Datenbanknutzer sind normal, er ist gerade angemeldet
  docker compose exec -T postgres psql -q -U a11 -d postgres < "$new/data/dump/all.sql" >/dev/null 2> "$new/meldungen.txt" || true
  [ "$(docker compose exec -T postgres psql -tA -U a11 -d synapse -c 'SELECT count(*) > 0 FROM users')" = t ] ||
    die "The database was not restored, details are in $new/meldungen.txt" "Die Datenbank wurde nicht wiederhergestellt, Einzelheiten in $new/meldungen.txt"
  for part in "${parts[@]}"; do
    [ -e "$new/data/$part" ] || continue
    if [ -e "$DATA_DIR/$part" ]; then mv "$DATA_DIR/$part" "$old/"; fi
    mv "$new/data/$part" "$DATA_DIR/"
  done
  # Telegram und Discord einschalten, wenn sie es zur Zeit der Sicherung waren
  profiles=$(sed -n 's/^COMPOSE_PROFILES=//p' "$new/data/dump/env" 2>/dev/null | tail -n1 || true)
  if [ -n "$profiles" ] && ! grep -q '^COMPOSE_PROFILES=' .env; then printf '\nCOMPOSE_PROFILES=%s\n' "$profiles" >> .env; fi
  # Die Sicherung kann älter sein als manche Netzwerke, setup.sh trägt diese wieder ein
  if mountpoint -q "$DATA_DIR"; then scripts/setup.sh; else scripts/setup.sh --unencrypted; fi
  msg "Restored. The previous data is still in $old and can be deleted once you have checked everything." \
    "Wiederhergestellt. Der vorherige Stand liegt noch in $old und kann nach einer Prüfung gelöscht werden."
}

case "${1:-}" in
  install) install "${2:-}" ;;
  run) run ;;
  status) ready; restic snapshots --tag a11chats ;;
  restore) restore ;;
  *) die "Usage: backup.sh install|run|status|restore" "Aufruf: backup.sh install|run|status|restore" ;;
esac

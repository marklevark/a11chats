#!/usr/bin/env bash
# Erzeugt Schlüssel und Konfiguration und startet A11Chats. Mehrfach ausführbar.
#   setup.sh                 verlangt den verschlüsselten Speicher
#   setup.sh --unencrypted   ohne Verschlüsselung, nur zum Testen
. "$(dirname "$0")/lib.sh"
if ! mountpoint -q "$DATA_DIR" && [ "${1:-}" != "--unencrypted" ]; then
  die "The encrypted volume is not open. Please run install.sh" "Der verschlüsselte Speicher ist nicht offen. Bitte install.sh starten"
fi

BRIDGES=(whatsapp signal gmessages instagram linkedin facebook)
# Mit scripts/network.sh eingeschaltet
for b in telegram discord; do [[ ",${COMPOSE_PROFILES:-}," != *",$b,"* ]] || BRIDGES+=("$b"); done
telegram_api=$DATA_DIR/secrets/telegram_api
if [[ " ${BRIDGES[*]} " == *" telegram "* ]] && [ ! -s "$telegram_api" ]; then
  die "The Telegram API key is missing. Please run scripts/network.sh on telegram" "Der API-Schlüssel für Telegram fehlt. Bitte scripts/network.sh on telegram starten"
fi
whatsapp_history=50000   # so viele alte Nachrichten je Chat
uid=${A11_UID:-1000}; gid=${A11_GID:-1000}
umask 077
mkdir -p "$DATA_DIR"/{secrets,postgres,synapse/media}
for b in "${BRIDGES[@]}"; do mkdir -p "$DATA_DIR/$b"; done
chmod 711 "$DATA_DIR" "$DATA_DIR/secrets"

secret() {
  local f="$DATA_DIR/secrets/$1"
  [ -s "$f" ] || openssl rand -hex 32 | tr -d '\n' > "$f"
  cat "$f"
}
db_pw=$(secret postgres_password)
chmod 644 "$DATA_DIR/secrets/postgres_password"   # der Datenbank-Container liest als eigener Nutzer
dp_as=$(secret doublepuppet_as); dp_hs=$(secret doublepuppet_hs)
reg=$(secret synapse_registration); mac=$(secret synapse_macaroon); form=$(secret synapse_form)

# Erlaubt den Bridges, vom Handy gesendete Nachrichten dem eigenen Konto zuzuordnen
cat > "$DATA_DIR/synapse/doublepuppet.yaml" <<Y
id: doublepuppet
url: null
as_token: $dp_as
hs_token: $dp_hs
sender_localpart: a11_doublepuppet
rate_limited: false
namespaces:
  users:
    - regex: '@.*:${SERVER_NAME//./\\.}'
      exclusive: false
Y

# split_portals: Mit mehreren Konten in einem Netzwerk hat jedes seine eigenen Chats. Sonst teilten sie
# sich gemeinsame Gruppen, und Antworten gingen von einem beliebigen Konto aus. Die Bridge stellt
# vorhandene Chats beim nächsten Start einmal um, danach lässt es sich nicht mehr abschalten.
for b in "${BRIDGES[@]}"; do
  dir=$(realpath "$DATA_DIR/$b")
  image=$(docker compose config --format json | python3 -c 'import json,sys; print(json.load(sys.stdin)["services"][sys.argv[1]]["image"])' "$b")
  run=(docker run --rm --network none --user "$uid:$gid" -v "$dir:/data")
  # Der Programmname weicht teils vom Netzwerk ab, je Image gibt es aber nur einen
  bridge=("${run[@]}" --entrypoint sh "$image" -c 'exec /usr/bin/mautrix-* "$@"' sh)
  [ -f "$dir/config.yaml" ] || "${bridge[@]}" -c /data/config.yaml -e
  # So viele alte Nachrichten je Chat. WhatsApp liefert sie auf einmal, bei den anderen
  # fragt die Bridge einzeln nach, zu viele Abrufe könnten dort das Konto auffällig machen.
  # Bei Discord kommt ein ganzer Server auf einmal dazu, dort bleibt es bei einem Abruf je Kanal.
  case $b in whatsapp) history=$whatsapp_history ;; gmessages) history=500 ;; discord) history=100 ;; *) history=200 ;; esac
  A_NAME=$b A_SERVER=$SERVER_NAME A_OWNER="@$OWNER:$SERVER_NAME" A_DP="as_token:$dp_as" \
  A_DB="postgres://a11:$db_pw@postgres/$b?sslmode=disable" \
  "${run[@]}" -e A_NAME -e A_SERVER -e A_OWNER -e A_DP -e A_DB --entrypoint yq "$image" -i '
    .homeserver.address = "http://synapse:8008" |
    .homeserver.domain = strenv(A_SERVER) |
    .appservice.address = "http://" + strenv(A_NAME) + ":" + (.appservice.port | tostring) |
    .appservice.hostname = "0.0.0.0" |
    .bridge.permissions = {strenv(A_OWNER): "admin"} |
    .bridge.split_portals = true |
    .database.type = "postgres" |
    .database.uri = strenv(A_DB) |
    .matrix.federate_rooms = false |
    .double_puppet.servers = {} |
    .double_puppet.secrets = {strenv(A_SERVER): strenv(A_DP)} |
    .encryption.allow = true |
    .encryption.default = true |
    .encryption.require = true |
    .encryption.self_sign = true |
    .backfill.enabled = true |
    .backfill.max_initial_messages = '"$history"' |
    .matrix.message_status_events = true |
    .bridge.cleanup_on_logout.enabled = true |
    .bridge.cleanup_on_logout.manual.private = "delete" |
    .bridge.cleanup_on_logout.manual.shared_no_users = "delete" |
    .provisioning.allow_matrix_auth = true |
    .logging.min_level = "info"
  ' /data/config.yaml
  # Namen ohne Netzwerk-Zusatz, die App zeigt das Netzwerk als Symbol
  names=
  case $b in
    whatsapp) names='{{or .FullName .BusinessName .PushName .Phone .RedactedPhone "Unbekannt"}}' ;;
    linkedin) names='{{ with .Organization }}{{ . }}{{ else }}{{ .FirstName }} {{ .LastName }}{{ end }}' ;;
    facebook) names='{{or .DisplayName .Username "Unbekannt"}}' ;;
  esac
  [ -z "$names" ] || A_NAMES=$names "${run[@]}" -e A_NAMES --entrypoint yq "$image" -i \
    '.network.displayname_template = strenv(A_NAMES)' /data/config.yaml
  # WhatsApp schickt den Verlauf nur beim Verbinden. Ohne Angabe wären es drei Monate.
  [ "$b" != whatsapp ] || "${run[@]}" --entrypoint yq "$image" -i '
    .network.history_sync.request_full_sync = true |
    .network.history_sync.full_sync_config.days_limit = 3650 |
    .network.history_sync.full_sync_config.size_mb_limit = 20000 |
    .network.history_sync.full_sync_config.storage_quota_mb = 20000
  ' /data/config.yaml
  case $b in
    # Fragt beim Verbinden nach der PIN, mit der Messenger den verschlüsselten Verlauf schützt
    facebook) "${run[@]}" --entrypoint yq "$image" -i '.network.e2ee_backfill = true' /data/config.yaml ;;
    telegram)
      { read -r api_id; read -r api_hash; } < "$telegram_api"
      A_ID=$api_id A_HASH=$api_hash "${run[@]}" -e A_ID -e A_HASH --entrypoint yq "$image" -i '
        .network.api_id = env(A_ID) |
        .network.api_hash = strenv(A_HASH) |
        .network.device_info.device_model = "A11Chats" |
        .network.sync.update_limit = 200 |
        .network.sync.create_limit = 200 |
        .network.animated_sticker.target = "webp" |
        .network.animated_sticker.convert_from_webm = true |
        .network.extev_polls = true
      ' /data/config.yaml ;;
    # Der Servername gehört dazu, sonst hießen viele Chats nur „#general“
    discord) "${run[@]}" --entrypoint yq "$image" -i '
        .network.channel_name_template = "{{if and .IsGuildChannel (not .IsCategory)}}#{{.Name}} ({{.GuildName}}){{else}}{{.Name}}{{end}}" |
        .network.guilds.guild_avatars_in_rooms = true |
        .network.extev_polls = true
      ' /data/config.yaml ;;
  esac
  [ -f "$dir/registration.yaml" ] || "${bridge[@]}" -g -c /data/config.yaml -r /data/registration.yaml
  cp "$dir/registration.yaml" "$DATA_DIR/synapse/$b.yaml"
done

# Wecksignal über Google, nur wenn scripts/push.sh einen Firebase-Zugang hinterlegt hat.
# Synapse ruft die Erweiterung über die eigene Adresse auf und sperrt solche sonst.
push=
[ ! -s "$DATA_DIR/synapse/push.json" ] || push="  - module: a11_push.Push
    config: { file: /data/push.json, gateway: 'http://127.0.0.1:8008/_matrix/push/v1/notify' }
ip_range_whitelist: ['127.0.0.1/32']"

# Server-Update aus der App, nur wenn es mit scripts/update.sh eingeschaltet ist
update=
if [ -e "$DATA_DIR/update.on" ]; then
  version=$(head -n1 VERSION 2>/dev/null || sed -n 's/^version: *\([0-9.]*\).*/\1/p' app/pubspec.yaml 2>/dev/null || true)
  update="  - module: a11_update.Update
    config: { owner: '@$OWNER:$SERVER_NAME', version: '${version:-0.0.0}', source: '${UPDATE_URL:-https://api.github.com/repos/tp-97/a11chats/releases/latest}' }"
fi

# Eingerichtetes Backup, das noch nichts gemeldet hat: Ab jetzt wartet die App auf die nächste Sicherung
backup=false
if [ -s "$DATA_DIR/secrets/backup_password" ]; then
  backup=true
  [ -e "$DATA_DIR/synapse/backup.json" ] || printf '{"last":0,"tried":%s,"ok":true}\n' "$(date +%s)" > "$DATA_DIR/synapse/backup.json"
fi

{ cat <<Y
server_name: $SERVER_NAME
public_baseurl: https://$SERVER_NAME/
pid_file: /tmp/homeserver.pid
report_stats: false
signing_key_path: /data/signing.key
media_store_path: /data/media
max_upload_size: 100M
listeners:
  - port: 8008
    type: http
    tls: false
    x_forwarded: true
    bind_addresses: ['0.0.0.0']
    resources:
      - names: [client]
database:
  name: psycopg2
  args: { user: a11, password: $db_pw, dbname: synapse, host: postgres, cp_min: 2, cp_max: 10 }
log_config: /data/log.yaml
registration_shared_secret: $reg
macaroon_secret_key: $mac
form_secret: $form
enable_registration: false
allow_guest_access: false
url_preview_enabled: false
max_event_delay_duration: 366d
federation_domain_whitelist: []
trusted_key_servers: []
encryption_enabled_by_default_for_room_type: all
rc_login:
  address: { per_second: 0.05, burst_count: 10 }
  account: { per_second: 0.05, burst_count: 10 }
  failed_attempts: { per_second: 0.02, burst_count: 5 }
# Nur eigene Konten: viele Chats auf einmal und schnelles Schreiben nicht bremsen
rc_message: { per_second: 20, burst_count: 200 }
rc_joins:
  local: { per_second: 20, burst_count: 500 }
rc_joins_per_room: { per_second: 20, burst_count: 200 }
rc_invites:
  per_room: { per_second: 20, burst_count: 500 }
  per_user: { per_second: 20, burst_count: 500 }
  per_issuer: { per_second: 20, burst_count: 500 }
rc_room_creation: { per_second: 5, burst_count: 200 }
rc_key_requests: { per_second: 50, burst_count: 500 }
# Alte Chats beim Trennen eines Netzwerks sofort entfernen
modules:
  - module: a11_delete_rooms.DeleteRooms
    config: {}
  # Fortschritt beim Laden alter Nachrichten für die App
  - module: a11_import_status.ImportStatus
    config: { networks: [$(IFS=,; echo "${BRIDGES[*]}")], limit: $whatsapp_history }
  # Stand der Sicherung für die App
  - module: a11_backup.Backup
    config: { owner: '@$OWNER:$SERVER_NAME', ready: $backup }
  # Linkvorschauen und Kartenbilder für die Web-App
  - module: a11_web.Web
    config: { owner: '@$OWNER:$SERVER_NAME' }
$update
$push
app_service_config_files:
  - /data/doublepuppet.yaml
Y
for b in "${BRIDGES[@]}"; do echo "  - /data/$b.yaml"; done; } > "$DATA_DIR/synapse/homeserver.yaml"
cat > "$DATA_DIR/synapse/log.yaml" <<'Y'
version: 1
formatters: { plain: { format: '%(asctime)s %(levelname)s %(name)s %(message)s' } }
handlers: { console: { class: logging.StreamHandler, formatter: plain } }
root: { level: WARNING, handlers: [console] }
disable_existing_loggers: false
Y
[ -f "$DATA_DIR/synapse/signing.key" ] || printf 'ed25519 a_a11 %s\n' "$(openssl rand -base64 32 | tr -d '=\n')" > "$DATA_DIR/synapse/signing.key"

docker compose up -d --wait postgres
for db in synapse "${BRIDGES[@]}"; do
  docker compose exec -T postgres psql -U a11 -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname='$db'" | grep -q 1 ||
    docker compose exec -T postgres createdb -U a11 -T template0 -E UTF8 -l C "$db"
done
# Neu anlegen statt nur starten, damit geänderte Einstellungen auch bei einem Update gelten
docker compose up -d --wait --force-recreate --no-deps synapse
docker compose up -d --wait --force-recreate --no-deps "${BRIDGES[@]}" proxy
msg "A11Chats is running." "A11Chats läuft."

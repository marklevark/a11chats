#!/usr/bin/env bash
# Schaltet Telegram und Discord ein oder aus. Alle anderen Netzwerke laufen immer.
#   network.sh on telegram    fragt nach dem eigenen API-Schlüssel von https://my.telegram.org/apps
#   network.sh on discord     Vorabversion, verstößt gegen die Regeln von Discord
#   network.sh off <name>     anhalten, die Daten bleiben
#   network.sh status
# Verbunden wird danach in der App. Anleitung: docs/server.de.md, Abschnitt „Telegram und Discord“
. "$(dirname "$0")/lib.sh"
api=$DATA_DIR/secrets/telegram_api
: "${COMPOSE_PROFILES:=}"
usage() { die "Usage: scripts/network.sh on|off telegram|discord, or status" "Aufruf: scripts/network.sh on|off telegram|discord, oder status"; }
is_on() { [[ ",$COMPOSE_PROFILES," == *",$1,"* ]]; }
setup() { if mountpoint -q "$DATA_DIR"; then scripts/setup.sh; else scripts/setup.sh --unencrypted; fi; }

# In .env, damit auch der Start nach einem Neustart davon weiß
save() {
  local list=() n new
  for n in ${COMPOSE_PROFILES//,/ }; do [ "$n" = "$1" ] || list+=("$n"); done
  [ "$2" = off ] || list+=("$1")
  COMPOSE_PROFILES=$(IFS=,; echo "${list[*]}"); export COMPOSE_PROFILES
  new=$(mktemp .env.XXXXXX)
  chmod --reference=.env "$new"
  { grep -v '^COMPOSE_PROFILES=' .env || true; [ -z "$COMPOSE_PROFILES" ] || echo "COMPOSE_PROFILES=$COMPOSE_PROFILES"; } > "$new"
  mv -f "$new" .env
}

ask_telegram() {
  [ ! -s "$api" ] || return 0
  local id hash
  msg "Telegram needs your own free API key:
1. Open https://my.telegram.org/apps and sign in with your phone number.
2. Create an app there. Any name will do.
3. Enter “App api_id” and “App api_hash” here." \
    "Telegram braucht einen eigenen, kostenlosen API-Schlüssel:
1. https://my.telegram.org/apps öffnen und mit der eigenen Nummer anmelden.
2. Dort eine App anlegen, der Name ist egal.
3. „App api_id“ und „App api_hash“ hier eingeben."
  read -rp "api_id: " id
  [[ "$id" =~ ^[1-9][0-9]{0,9}$ ]] || die "The api_id is a number" "Die api_id ist eine Zahl"
  read -rsp "api_hash $(msg "(your input stays hidden)" "(Eingabe bleibt unsichtbar)"): " hash; echo
  [[ "$hash" =~ ^[0-9a-f]{32}$ ]] || die "The api_hash has 32 characters, 0-9 and a-f" "Der api_hash hat 32 Zeichen aus 0-9 und a-f"
  (umask 077; printf '%s\n%s\n' "$id" "$hash" > "$api")
}

warn_discord() {
  local yes
  msg "Discord doesn't allow other apps to use personal accounts and may suspend yours.
The Discord bridge is also still a preview, so some things may not work." \
    "Discord erlaubt anderen Programmen den Zugriff auf persönliche Konten nicht und kann deins sperren.
Außerdem ist die Discord-Bridge noch eine Vorabversion, manches klappt vielleicht nicht."
  read -rp "$(msg "Turn it on anyway? (yes/no) " "Trotzdem einschalten? (ja/nein) ")" yes
  [[ "$yes" =~ ^(yes|ja)$ ]] || die "Cancelled, nothing was changed" "Abgebrochen, nichts geändert"
}

name=${2:-}
case "${1:-status}" in
  on | off) [[ "$name" =~ ^(telegram|discord)$ ]] || usage ;;
  status) for name in telegram discord; do echo "$name: $(if is_on "$name"; then msg on an; else msg off aus; fi)"; done; exit ;;
  *) usage ;;
esac
[ -d "$DATA_DIR/synapse" ] || die "Run install.sh first" "Zuerst install.sh ausführen"
if [ "$1" = on ]; then
  if [ "$name" = telegram ]; then ask_telegram; elif ! is_on discord; then warn_discord; fi
  # Erst laden, dann eintragen: Ohne Image würde sonst auch jeder spätere Start scheitern
  COMPOSE_PROFILES=$name docker compose pull "$name"
  save "$name" on
  setup
  msg "Now connect ${name^} in the app under “Networks”." "${name^} jetzt in der App unter „Netzwerke“ verbinden."
else
  is_on "$name" || die "${name^} is already off" "${name^} ist schon aus"
  docker compose rm --stop --force "$name"
  save "$name" off
  setup
  msg "${name^} is off. Its chats stay in the app without new messages. To remove them, turn it on again and disconnect it in the app." \
    "${name^} ist aus. Die Chats bleiben ohne neue Nachrichten in der App. Zum Entfernen wieder einschalten und in der App trennen."
fi

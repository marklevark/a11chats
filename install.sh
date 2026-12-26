#!/usr/bin/env bash
# Richtet a11chats einmalig ein. Danach läuft alles über die App.
set -euo pipefail
cd "$(dirname "$0")"
die() { echo "Fehler: $*" >&2; exit 1; }
[ "$(id -u)" -ne 0 ] || die "Bitte als normaler Benutzer starten, nicht als root"
for t in docker python3 openssl base32 cryptsetup sudo; do
  command -v "$t" >/dev/null || [ -x "/usr/sbin/$t" ] || die "$t fehlt"
done
docker compose version >/dev/null 2>&1 || die "Docker Compose fehlt oder ist nicht erlaubt"
export PATH="$PATH:/usr/sbin"

if [ ! -f .env ]; then
  read -rp "Adresse des Servers (z. B. chat.example.org): " server
  read -rp "Benutzername (Kleinbuchstaben): " owner
  [[ "$server" =~ ^[a-z0-9.-]+$ ]] || die "Ungültige Adresse"
  [[ "$owner" =~ ^[a-z0-9._-]+$ ]] || die "Ungültiger Benutzername"
  echo; docker network ls --filter driver=bridge --format '  {{.Name}}'
  read -rp "Docker-Netzwerk eines vorhandenen Tunnels (leer = keines): " net
  sed -e "s/^SERVER_NAME=.*/SERVER_NAME=$server/" -e "s/^OWNER=.*/OWNER=$owner/" .env.example > .env
  { echo; echo "A11_UID=$(id -u)"; echo "A11_GID=$(id -g)"; } >> .env
  if [ -n "$net" ]; then
    docker network inspect "$net" >/dev/null 2>&1 || die "Netzwerk $net gibt es nicht"
    { echo "COMPOSE_FILE=docker-compose.yml:compose.tunnel.yml"; echo "TUNNEL_NETWORK=$net"; } >> .env
  fi
fi
. scripts/lib.sh

if [ "$(scripts/encryption.sh status)" = geschlossen ]; then
  if [ -e "$VAULT_FILE" ]; then
    scripts/encryption.sh open
  else
    echo; echo "Verschlüsselung wird eingerichtet (sudo fragt nach deinem Linux-Passwort)."
    scripts/encryption.sh create
  fi
fi
if [ ! -e /etc/systemd/system/a11chats.service ]; then scripts/encryption.sh autostart; fi
scripts/setup.sh
if [ ! -e "$DATA_DIR/.account" ]; then
  echo; scripts/create-user.sh
  touch "$DATA_DIR/.account"
fi
if [ ! -e "$BACKUP_DIR/config" ] && [ -s "$DATA_DIR/secrets/backup_password" ]; then
  echo; echo "Tägliches Backup wird eingerichtet."
  scripts/backup.sh install
fi
echo; echo "Fertig. In der App anmelden mit: https://$SERVER_NAME"
if [ -n "${TUNNEL_NETWORK:-}" ]; then
  echo "Falls noch nicht geschehen: im Tunnel $SERVER_NAME auf http://a11-proxy:8080 zeigen lassen."
else
  echo "Falls noch nicht geschehen: Reverse Proxy oder Tunnel auf $HTTP_BIND zeigen lassen."
fi

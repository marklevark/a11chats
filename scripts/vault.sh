#!/usr/bin/env bash
# Verschlüsselter Tresor (LUKS2) für alle Laufzeitdaten.
#   vault.sh create   einmalig anlegen
#   vault.sh open     nach jedem Neustart öffnen und a11chats starten
#   vault.sh close    a11chats stoppen und Tresor schließen
#   vault.sh status
. "$(dirname "$0")/lib.sh"
: "${VAULT_FILE:?}"
name=a11chats-vault
is_open() { mountpoint -q "$DATA_DIR"; }
unlock() { sudo cryptsetup open --type luks2 "$VAULT_FILE" "$name"; }
attach() { sudo mount -o nodev,nosuid,noatime "/dev/mapper/$name" "$DATA_DIR"; }

case "${1:-}" in
  create)
    [ ! -e "$VAULT_FILE" ] || die "$VAULT_FILE existiert bereits"
    if [ -d "$DATA_DIR" ] && [ -n "$(ls -A "$DATA_DIR")" ]; then die "$DATA_DIR ist nicht leer"; fi
    echo "Das Passwort lässt sich nicht wiederherstellen. Bewahre es außerhalb des Servers auf."
    (umask 077; truncate -s "${VAULT_SIZE:-100G}" "$VAULT_FILE")
    cryptsetup luksFormat --type luks2 --verify-passphrase --batch-mode "$VAULT_FILE" ||
      die "Tresor nicht angelegt. Unfertige Datei bitte von Hand entfernen: $VAULT_FILE"
    unlock
    sudo mkfs.ext4 -q -L a11chats "/dev/mapper/$name"
    mkdir -p "$DATA_DIR"
    attach
    sudo chown "$(id -u):$(id -g)" "$DATA_DIR"
    sudo chmod 711 "$DATA_DIR"
    echo "Tresor ist offen: $DATA_DIR"
    ;;
  open)
    if ! is_open; then
      [ -e "/dev/mapper/$name" ] || unlock
      attach
    fi
    if [ -f "$DATA_DIR/synapse/homeserver.yaml" ]; then docker compose up -d; fi
    ;;
  close)
    docker compose down
    if is_open; then sudo umount "$DATA_DIR"; fi
    if [ -e "/dev/mapper/$name" ]; then sudo cryptsetup close "$name"; fi
    echo "Tresor ist geschlossen."
    ;;
  status) if is_open; then echo offen; else echo geschlossen; fi ;;
  *) die "Aufruf: vault.sh create|open|close|status" ;;
esac

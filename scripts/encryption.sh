#!/usr/bin/env bash
# Verschlüsselter Speicher für alle Chats, Medien und Schlüssel (LUKS2).
# install.sh richtet ihn automatisch ein, im Alltag ist nichts zu tun.
#   encryption.sh create   anlegen, Schlüssel erzeugen, Autostart einrichten
#   encryption.sh autostart  Autostart erneut einrichten
#   encryption.sh open     von Hand öffnen (fragt nach dem Notfall-Code)
#   encryption.sh close    A11Chats stoppen und Speicher schließen
#   encryption.sh status
. "$(dirname "$0")/lib.sh"
: "${VAULT_FILE:?}"
name=a11chats-data
unit=/etc/systemd/system/a11chats.service
keyfile=/etc/a11chats.key
is_open() { mountpoint -q "$DATA_DIR"; }
attach() { sudo mount -o nodev,nosuid,noatime "/dev/mapper/$name" "$DATA_DIR"; }

create() {
  [ ! -e "$VAULT_FILE" ] || die "$VAULT_FILE already exists" "$VAULT_FILE existiert bereits"
  if [ -d "$DATA_DIR" ] && [ -n "$(ls -A "$DATA_DIR")" ]; then die "$DATA_DIR is not empty" "$DATA_DIR ist nicht leer"; fi
  mkdir -p "$DATA_DIR"
  local file data here code
  file=$(realpath -m "$VAULT_FILE"); data=$(realpath "$DATA_DIR"); here=$(pwd)
  case "$file$data$here" in *[!A-Za-z0-9/._-]*) die "The folder path must not contain spaces or special characters" "Der Ordnerpfad darf keine Leer- oder Sonderzeichen enthalten" ;; esac
  sudo -v

  # Notfall-Code: 160 Bit Zufall in gut abschreibbaren Gruppen
  code=$(openssl rand 20 | base32 | sed 's/.\{4\}/&-/g; s/-$//')
  (umask 077; truncate -s "${VAULT_SIZE:-100G}" "$file")
  printf '%s' "$code" | cryptsetup luksFormat --type luks2 --batch-mode --key-file - "$file"

  msg "
  =================== RECOVERY CODE ====================
   $code
  ======================================================
  Please store it outside this server now, for example in your
  password manager. You only need it if the hardware fails,
  and it can't be shown again later.
" "
  ==================== NOTFALL-CODE ====================
   $code
  ======================================================
  Bitte jetzt außerhalb dieses Servers aufheben, zum Beispiel im
  Passwort-Manager. Er wird nur gebraucht, wenn die Hardware
  defekt ist, und lässt sich später nicht erneut anzeigen.
"
  if [ -t 0 ]; then read -rp "$(msg "Stored it? Press Enter to continue. " "Aufgehoben? Mit Enter weiter. ")" _; fi

  printf '%s' "$code" | sudo cryptsetup open --type luks2 --key-file - "$file" "$name"
  sudo mkfs.ext4 -q -L a11chats "/dev/mapper/$name"
  attach
  sudo chown "$(id -u):$(id -g)" "$DATA_DIR"
  sudo chmod 711 "$DATA_DIR"
  # Das Backup nutzt denselben Code. Er liegt nur im verschlüsselten Speicher.
  (umask 077; mkdir -p "$DATA_DIR/secrets"; printf '%s' "$code" > "$DATA_DIR/secrets/backup_password")

  autostart "$code"
}

# Schlüssel für automatische Neustarts hinterlegen und Systemdienst anlegen
autostart() {
  local code=${1:-} file data here attach_bin unlock_opts old_key=
  if sudo test -f "$keyfile"; then
    old_key=1   # frühere Schlüsseldatei: damit freischalten und danach ersetzen
  elif [ -z "$code" ]; then
    read -rp "$(msg "Recovery code: " "Notfall-Code: ")" code
  fi
  file=$(realpath "$VAULT_FILE"); data=$(realpath "$DATA_DIR"); here=$(pwd)
  attach_bin=$(command -v systemd-cryptsetup || echo /usr/lib/systemd/systemd-cryptsetup)
  [ -x "$attach_bin" ] || die "systemd-cryptsetup is missing (package systemd-cryptsetup)" "systemd-cryptsetup fehlt (Paket systemd-cryptsetup)"

  # Fehlende Unterstützung für den Sicherheitschip nachinstallieren (Debian/Ubuntu)
  local chip
  chip=$(systemd-cryptenroll --tpm2-device=list 2>&1 || true)
  if [ -e /dev/tpmrm0 ] && [[ "$chip" == *"not installed"* ]] && command -v apt-get >/dev/null; then
    sudo apt-get install -y -q libtss2-rc0t64 || sudo apt-get install -y -q libtss2-rc0 || true
  fi

  # Schlüssel für den automatischen Start: Sicherheitschip, sonst Schlüsseldatei
  if [ -e /dev/tpmrm0 ] && enroll_chip && chip_opens; then
    unlock_opts="- luks,tpm2-device=auto,headless=true"
    msg "The key is stored in the security chip of this machine." "Der Schlüssel liegt im Sicherheitschip dieses Geräts."
  elif [ -n "$old_key" ]; then
    die "The security chip could not be set up. Everything stays as it was." "Der Sicherheitschip ließ sich nicht einrichten. Es bleibt alles, wie es war."
  else
    sudo sh -c "umask 077; openssl rand -out $keyfile 64"
    printf '%s' "$code" | sudo cryptsetup luksAddKey --key-file - "$file" "$keyfile"
    unlock_opts="$keyfile luks,headless=true"
    msg "WARNING: No usable security chip (TPM 2.0). The key is stored on the system disk.
Anyone who steals this disk can decrypt the data." \
      "WARNUNG: Kein nutzbarer Sicherheitschip (TPM 2.0). Der Schlüssel liegt auf der
Systemplatte. Wer diese Platte stiehlt, kann die Daten entschlüsseln."
  fi

  sudo tee "$unit" >/dev/null <<U
[Unit]
Description=A11Chats
Requires=docker.service
After=docker.service network-online.target
Wants=network-online.target
RequiresMountsFor=$file $data

[Service]
Type=oneshot
RemainAfterExit=yes
WorkingDirectory=$here
ExecStart=/bin/sh -c 'test -e /dev/mapper/$name || $attach_bin attach $name $file $unlock_opts'
ExecStart=/bin/sh -c 'mountpoint -q $data || mount -o nodev,nosuid,noatime /dev/mapper/$name $data'
ExecStart=/usr/bin/env docker compose up -d

[Install]
WantedBy=multi-user.target
U
  sudo systemctl daemon-reload
  sudo systemctl enable --quiet a11chats.service

  # Erst jetzt, nach erfolgreichem Test des Chips, die alte Schlüsseldatei entwerten
  if [ -n "$old_key" ]; then
    sudo cryptsetup luksRemoveKey "$file" "$keyfile"
    sudo rm /etc/a11chats.key
    msg "The old key file has been revoked and deleted." "Die alte Schlüsseldatei ist ungültig gemacht und gelöscht."
  fi
}

# Nutzen die Variablen von autostart
enroll_chip() {
  if [ -n "$old_key" ]; then
    sudo systemd-cryptenroll --unlock-key-file="$keyfile" --wipe-slot=tpm2 --tpm2-device=auto --tpm2-pcrs=7 "$file"
  else
    printf '%s' "$code" | sudo systemd-cryptenroll --unlock-key-file=/dev/stdin \
      --wipe-slot=tpm2 --tpm2-device=auto --tpm2-pcrs=7 "$file"
  fi
}
chip_opens() {
  sudo cryptsetup open --test-passphrase --token-only --token-type systemd-tpm2 "$file"
}

case "${1:-}" in
  create) create ;;
  autostart) autostart ;;
  open)
    if ! is_open; then
      [ -e "/dev/mapper/$name" ] || sudo cryptsetup open --type luks2 "$VAULT_FILE" "$name"
      attach
    fi
    if [ -f "$DATA_DIR/synapse/homeserver.yaml" ]; then docker compose up -d; fi
    ;;
  close)
    docker compose down
    if is_open; then sudo umount "$DATA_DIR"; fi
    if [ -e "/dev/mapper/$name" ]; then sudo cryptsetup close "$name"; fi
    ;;
  status) if is_open; then msg open offen; else msg closed geschlossen; fi ;;
  *) die "Usage: encryption.sh create|autostart|open|close|status" "Aufruf: encryption.sh create|autostart|open|close|status" ;;
esac

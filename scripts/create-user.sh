#!/usr/bin/env bash
# Legt das Konto OWNER an. Fragt nach dem Passwort oder liest es mit --stdin.
. "$(dirname "$0")/lib.sh"
if [ "${1:-}" = "--stdin" ]; then
  IFS= read -r pw
else
  read -rsp "$(msg "Password for $OWNER (at least 12 characters): " "Passwort für $OWNER (mindestens 12 Zeichen): ")" pw; echo
  read -rsp "$(msg "Repeat the password: " "Passwort wiederholen: ")" pw2; echo
  [ "$pw" = "$pw2" ] || die "The passwords do not match" "Die Passwörter stimmen nicht überein"
fi
[ "${#pw}" -ge 12 ] || die "The password is too short" "Das Passwort ist zu kurz"
# Der Server bekommt nur einen abgeleiteten Schlüssel, nie das Passwort selbst.
# Muss zu DerivedKeys in app/lib/core/account.dart passen.
printf '%s' "$pw" | python3 -c '
import hashlib, sys
salt = f"a11chats/login/@{sys.argv[1]}:{sys.argv[2]}"
sys.stdout.write(hashlib.pbkdf2_hmac("sha512", sys.stdin.buffer.read(), salt.encode(), 600000, 32).hex())
' "$OWNER" "$SERVER_NAME" | docker compose exec -T synapse register_new_matrix_user \
  -c /data/homeserver.yaml -u "$OWNER" --password-file /dev/stdin --no-admin http://localhost:8008

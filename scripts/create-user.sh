#!/usr/bin/env bash
# Legt das Konto OWNER an und fragt nach dem Passwort.
. "$(dirname "$0")/lib.sh"
docker compose exec synapse register_new_matrix_user -c /data/homeserver.yaml -u "$OWNER" --no-admin http://localhost:8008

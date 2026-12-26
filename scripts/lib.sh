# shellcheck shell=bash
# Gemeinsame Hilfen, wird von den anderen Skripten eingebunden.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
die() { echo "Fehler: $*" >&2; exit 1; }
[ -f .env ] || die ".env fehlt. Zuerst: cp .env.example .env"
set -a; . ./.env; set +a
: "${SERVER_NAME:?}" "${OWNER:?}" "${DATA_DIR:?}"
[[ "$SERVER_NAME" =~ ^[a-z0-9.-]+$ ]] || die "SERVER_NAME ist ungültig"
[[ "$OWNER" =~ ^[a-z0-9._-]+$ ]] || die "OWNER darf nur a-z, 0-9, Punkt, _ und - enthalten"

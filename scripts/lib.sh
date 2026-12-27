# shellcheck shell=bash
# Gemeinsame Hilfen, wird von den anderen Skripten eingebunden.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
. scripts/lang.sh
[ -f .env ] || die ".env is missing. First run: cp .env.example .env" ".env fehlt. Zuerst: cp .env.example .env"
set -a; . ./.env; set +a
: "${SERVER_NAME:?}" "${OWNER:?}" "${DATA_DIR:?}"
[[ "$SERVER_NAME" =~ ^[a-z0-9.-]+$ ]] || die "SERVER_NAME is invalid" "SERVER_NAME ist ungültig"
[[ "$OWNER" =~ ^[a-z0-9._-]+$ ]] || die "OWNER may only contain a-z, 0-9, dot, _ and -" "OWNER darf nur a-z, 0-9, Punkt, _ und - enthalten"

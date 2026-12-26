#!/usr/bin/env bash
# Bricht ab, wenn vorgemerkte Änderungen Geheimnisse oder persönliche Daten enthalten.
# Eigene Suchmuster stehen zeilenweise in .private-patterns (nicht im Repo).
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

fail=0
files=$(git diff --cached --name-only --diff-filter=ACMR)
[ -z "$files" ] && exit 0

if grep -E '(^|/)(\.env(\..+)?|LOCAL\.md|\.private-patterns|registration\.yaml)$|\.(pem|key|jks|keystore)$' <<<"$files" | grep -vE '(^|/)\.env\.example$'; then
  echo "Gesperrte Datei vorgemerkt (siehe oben)." >&2
  fail=1
fi

added=$(git diff --cached --no-color -U0 --diff-filter=ACMR | grep -E '^\+' || true)

if grep -qE 'gsk_[A-Za-z0-9]{20,}|gh[pousr]_[A-Za-z0-9]{30,}|syt_[A-Za-z0-9_]{20,}|BEGIN [A-Z ]*PRIVATE KEY' <<<"$added"; then
  echo "Mögliches Zugangs-Token gefunden." >&2
  fail=1
fi

if [ -f .private-patterns ]; then
  patterns=$(grep -vE '^[[:space:]]*(#|$)' .private-patterns || true)
  if [ -n "$patterns" ] && grep -qiF -f <(printf '%s\n' "$patterns") <<<"$added"$'\n'"$files"; then
    echo "Persönliche Daten gefunden (Muster aus .private-patterns)." >&2
    fail=1
  fi
else
  echo "Hinweis: .private-patterns fehlt, persönliche Muster werden nicht geprüft." >&2
fi

[ "$fail" -eq 0 ] || { echo "Commit abgebrochen." >&2; exit 1; }

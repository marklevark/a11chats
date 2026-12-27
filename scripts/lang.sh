# shellcheck shell=bash
# Meldungen auf Englisch, bei deutscher Systemsprache auf Deutsch. Wird von install.sh und lib.sh eingebunden.
# Die Texte sind nur für Menschen: Kein Skript darf sie auswerten.
case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in de*) german=1 ;; *) german= ;; esac
# Aufruf: msg "English" "Deutsch"
msg() { if [ -n "$german" ]; then printf '%s\n' "$2"; else printf '%s\n' "$1"; fi; }
die() { msg "Error: $1" "Fehler: $2" >&2; exit 1; }

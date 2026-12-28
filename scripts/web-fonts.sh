#!/usr/bin/env bash
# Holt die Noto-Schriften der Web-App nach app/web/fonts, danach kommt flutter build web. Der
# Server liefert sie selbst aus, sonst lädt der Browser Emojis und fremde Schriftzeichen bei Google.
# Welche Dateien es sind, steht im Flutter-SDK, ihre Prüfsummen stehen in web-fonts.sha256.
# Aufruf: scripts/web-fonts.sh
#         scripts/web-fonts.sh --renew   (nach einem Flutter-Update: Prüfsummen neu schreiben)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
die() { echo "Fehler: $*" >&2; exit 1; }
for p in flutter curl sha256sum; do command -v "$p" >/dev/null || die "$p fehlt"; done

sums=$PWD/scripts/web-fonts.sha256 fonts=app/web/fonts
sdk=$(flutter --version --machine | sed -n 's/.*"flutterRoot": *"\(.*\)".*/\1/p')
source=$sdk/engine/src/flutter/lib/web_ui/lib/src/engine/font_fallback_data.dart
[ -f "$source" ] || die "Schriftliste nicht gefunden: $source"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
grep -oE "[a-z0-9]+/v[0-9]+/[A-Za-z0-9_.-]+\.(woff2|ttf|otf)" "$source" | LC_ALL=C sort -u > "$tmp/list" ||
  die "Im Flutter-SDK stehen keine Schriften mehr, web-fonts.sh anpassen"

if [ "${1:-}" != --renew ]; then
  cut -c67- "$sums" | cmp -s - "$tmp/list" ||
    die "Dieses Flutter braucht andere Schriften als in web-fonts.sha256. Mit scripts/web-fonts.sh --renew erneuern und $fonts/LICENSE.txt prüfen"
  if (cd "$fonts" && sha256sum --check --status "$sums" >/dev/null 2>&1); then exit 0; fi
fi

mkdir "$tmp/new"
sed 's#.*#url = "https://fonts.gstatic.com/s/&"\noutput = "&"#' "$tmp/list" > "$tmp/curl"
(cd "$tmp/new" && curl -fsS --proto '=https' --retry 3 --create-dirs --parallel --parallel-max 20 -K "$tmp/curl")
if [ "${1:-}" = --renew ]; then
  (cd "$tmp/new" && tr '\n' '\0' < "$tmp/list" | xargs -0 sha256sum) > "$tmp/sums"
  cp "$tmp/sums" "$sums"
fi
(cd "$tmp/new" && sha256sum --check --quiet "$sums") || die "Prüfsummen passen nicht, nichts übernommen"
cp -r "$tmp/new/." "$fonts/"
echo "$(wc -l < "$tmp/list") Schriftdateien in $fonts"

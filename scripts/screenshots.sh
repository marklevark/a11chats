#!/usr/bin/env bash
# Erzeugt die Bilder der Projektseite in docs/images neu. Die Oberfläche ist echt, die Chats sind
# erfunden (app/test/screenshots_test.dart). Braucht flutter, magick, Chrome und Noto Color Emoji.
# social.png wird auf GitHub von Hand hochgeladen: Settings → General → Social preview.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
die() { echo "Fehler: $*" >&2; exit 1; }
chrome=${CHROME:-$(command -v google-chrome || command -v chromium || true)}
[ -n "$chrome" ] || die "Chrome oder Chromium fehlt"
for p in flutter magick; do command -v "$p" >/dev/null || die "$p fehlt"; done

out=$PWD/docs/images
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
(cd app && A11_SHOTS=$tmp flutter test test/screenshots_test.dart)
cp "$out/logo.svg" "$tmp/"

# Aufruf: page Name Breite Höhe, das HTML kommt über die Standardeingabe
page() {
  cat - > "$tmp/$1.html"
  "$chrome" --headless=new --disable-gpu --hide-scrollbars --allow-file-access-from-files --force-device-scale-factor=2 \
    --default-background-color=00000000 --window-size="$2,$3" --screenshot="$tmp/$1.png" "file://$tmp/$1.html" 2>/dev/null
}
style='<style>
  * { box-sizing: border-box; margin: 0 }
  body { font-family: Roboto, sans-serif; overflow: hidden }
  .phone { display: block; border: 7px solid #1b2220; border-radius: 38px; outline: 1px solid #55605c }
</style>'

page phones 1000 660 <<H
<!doctype html>$style
<style>body { display: flex; justify-content: space-between; align-items: center; padding: 0 12px } .phone { width: 304px }</style>
<img class="phone" src="inbox.png"><img class="phone" src="merged.png"><img class="phone" src="group.png">
H

# Je Theme ein Bild mit Chatliste und Chat
themes=()
for list in "$tmp"/theme-*-list.png; do
  name=$(basename "$list" -list.png)
  themes+=("$name")
  page "$name" 660 660 <<H
<!doctype html>$style
<style>body { display: flex; justify-content: space-between; align-items: center; padding: 0 12px } .phone { width: 304px }</style>
<img class="phone" src="$name-list.png"><img class="phone" src="$name-chat.png">
H
done

for look in "" -dark; do
  page "desktop$look" 1000 638 <<H
<!doctype html>$style
<style>body { padding: 4px } img { display: block; width: 992px; border-radius: 12px; outline: 1px solid #8886 }</style>
<img src="web$look.png">
H
done

page social 1280 640 <<H
<!doctype html>$style
<style>
  body { background: #fff; color: #111b2b }
  .text { position: absolute; left: 80px; top: 150px; width: 560px }
  .text img { width: 190px; display: block; margin-bottom: 30px }
  h1 { font-size: 76px; font-weight: 700; letter-spacing: -1.5px }
  p { font-size: 33px; line-height: 1.35; color: #556070; margin-top: 14px }
  .phone { position: absolute; width: 318px }
</style>
<div class="text"><img src="logo.svg"><h1>A11Chats</h1><p>All your chats in one place,<br>on your own server.</p></div>
<img class="phone" style="left: 600px; top: 60px" src="inbox.png">
<img class="phone" style="left: 938px; top: 130px" src="group.png">
H

# Bilder früherer Themes sollen nicht liegen bleiben
rm -f "$out"/theme-*.webp
for f in phones desktop desktop-dark "${themes[@]}"; do magick "$tmp/$f.png" -strip -quality 88 "$out/$f.webp"; done
# GitHub nimmt höchstens 1 MB
magick "$tmp/social.png" -resize 1280x640 -strip "PNG24:$out/social.png"
ls -l "$out"

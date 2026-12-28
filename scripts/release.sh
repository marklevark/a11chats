#!/usr/bin/env bash
# Baut Android-App und Server-Paket und veröffentlicht beides auf GitHub. Installierte Apps und
# Server finden es dort als Update.
# Aufruf: scripts/release.sh "Was ist neu"   (der Text steht in der App unter „Neuerungen“)
# Vorher in app/pubspec.yaml Version und Zahl hinter dem + erhöhen, committen und pushen.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
die() { echo "Fehler: $*" >&2; exit 1; }

notes=${1:-}
[ -n "$notes" ] || die 'Neuerungen fehlen. Aufruf: scripts/release.sh "Was ist neu"'
for p in flutter gh unzip ssh-keygen; do command -v "$p" >/dev/null || die "$p fehlt"; done
[ -f app/android/key.properties ] || die "app/android/key.properties fehlt. Ohne den eigenen Schlüssel nehmen installierte Apps das Update nicht an."
sign=${A11_UPDATE_KEY:-$HOME/.config/a11chats/server-update}
[ -f "$sign" ] || die "$sign fehlt. Damit werden Server-Updates signiert, der öffentliche Teil steht in config/release-signers"
grep -qF "$(ssh-keygen -y -f "$sign" | cut -d' ' -f1,2)" config/release-signers || die "$sign passt nicht zu config/release-signers"

full=$(sed -n 's/^version: *//p' app/pubspec.yaml)
[[ "$full" =~ ^([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)$ ]] || die "Version in app/pubspec.yaml muss wie 1.2.3+4 aussehen"
version=${BASH_REMATCH[1]} build=${BASH_REMATCH[2]} tag=v${BASH_REMATCH[1]}

[ -z "$(git status --porcelain)" ] || die "Es gibt noch nicht committete Änderungen"
git fetch --quiet --tags origin
commit=$(git rev-parse HEAD)
[ -n "$(git branch -r --contains "$commit")" ] || die "Der letzte Commit ist noch nicht gepusht"
! git rev-parse -q --verify "refs/tags/$tag" >/dev/null || die "$tag gibt es schon. Version in app/pubspec.yaml erhöhen"
last=$(git tag --list 'v*' --sort=-v:refname | head -n1)
if [ -n "$last" ]; then
  before=$(git show "$last:app/pubspec.yaml" | sed -n 's/^version:.*+//p')
  [ "$build" -gt "$before" ] || die "Die Zahl hinter dem + muss größer als $before sein, sonst lehnt Android das Update ab"
fi

out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
# Gebaut wird der committete Stand in einem neutralen Ordner. Zusammen mit remap-path-prefix
# bleiben so Benutzername und Pfade dieses Rechners aus der App heraus.
git archive HEAD app scripts/web-fonts.sh scripts/web-fonts.sha256 | tar -x -C "$out"
ln -s "$PWD/app/android/key.properties" "$out/app/android/key.properties"
export CARGO_ENCODED_RUSTFLAGS="--remap-path-prefix=$HOME=/build"
"$out/scripts/web-fonts.sh"
(cd "$out/app" && flutter test && flutter build apk --release --split-per-abi && flutter build web --release --no-web-resources-cdn)

patterns=
[ ! -f .private-patterns ] || patterns=$(grep -vE '^[[:space:]]*(#|$)' .private-patterns || true)
for abi in arm64-v8a armeabi-v7a x86_64; do
  apk=$out/a11chats-$version-$abi.apk
  cp "$out/app/build/app/outputs/flutter-apk/app-$abi-release.apk" "$apk"
  # Ohne Pipe: grep hört beim ersten Fund auf, unzip scheitert dann, und pipefail machte daraus „nichts gefunden“
  if [ -n "$patterns" ] && grep -aqiF -f <(printf '%s\n' "$patterns") < <(unzip -p "$apk"); then
    die "Persönliche Daten in $(basename "$apk") gefunden (Muster aus .private-patterns)"
  fi
done

# Paket für den Server, siehe scripts/update.sh
mkdir "$out/server"
git archive HEAD config scripts docker-compose.yml compose.tunnel.yml install.sh .env.example README.md LICENSE | tar -x -C "$out/server"
cp -r "$out/app/build/web" "$out/server/web"
echo "$version" > "$out/server/VERSION"
chmod -R u=rwX,go=rX "$out/server"
if [ -n "$patterns" ] && grep -raqiF -f <(printf '%s\n' "$patterns") "$out/server"; then
  die "Persönliche Daten im Server-Paket gefunden (Muster aus .private-patterns)"
fi
server=$out/a11chats-$version-server.tar.gz
tar -czf "$server" --owner=0 --group=0 --numeric-owner -C "$out/server" .
ssh-keygen -q -Y sign -f "$sign" -n a11chats-server "$server"

gh release create "$tag" "$out"/*.apk "$server" "$server.sig" --target "$commit" --title "A11Chats $version" --notes "$notes"

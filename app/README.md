# App

Eine Flutter-App für Android und Web. Der Server liefert die Web-Version selbst aus.

```bash
../scripts/web-fonts.sh                              # Noto-Schriften holen
flutter build web --release --no-web-resources-cdn   # Ergebnis nach ../web kopieren
flutter build apk --release --split-per-abi
flutter test
```

Emojis und fremde Schriftzeichen lädt die Web-App vom eigenen Server statt von Google. `web-fonts.sh` holt die Noto-Schriften dafür vor dem Bauen nach `web/fonts` und vergleicht sie mit `scripts/web-fonts.sha256`. Nach einem Flutter-Update meldet das Skript, wenn sich die Liste geändert hat, dann einmal mit `--renew` aufrufen. Die APK enthält sie nicht. Lizenz: [SIL OFL 1.1](web/fonts/LICENSE.txt).

Zum Bauen für Android braucht es zusätzlich Rust, weil die Verschlüsselung (vodozemac) daraus übersetzt wird.

Ohne eigene Signatur wird die APK mit dem Testschlüssel deines Rechners signiert. Für Updates über mehrere Rechner hinweg lege `android/key.properties` an:

```properties
storeFile=/pfad/zum/schluessel.jks
storePassword=…
keyAlias=a11chats
keyPassword=…
```

## Neue Version veröffentlichen

Version und Zahl hinter dem `+` in `pubspec.yaml` erhöhen, committen und pushen, dann:

```bash
../scripts/release.sh "Was ist neu"
```

Das Skript baut die APKs und das Paket für den Server, prüft beides auf persönliche Daten und legt ein GitHub-Release an. Installierte Apps finden es dort als Update. Android nimmt es nur an, wenn es mit demselben Schlüssel signiert ist.

Wer eine eigene Variante verteilt, baut mit `--dart-define=UPDATE_URL=https://api.github.com/repos/NAME/REPO/releases/latest`. Auf dem Server gehört dieselbe Adresse als `UPDATE_URL` in die `.env`.

Server-Updates werden mit `~/.config/a11chats/server-update` signiert (`ssh-keygen -t ed25519`), der öffentliche Teil steht in `config/release-signers`. Geht der Schlüssel verloren, nehmen bestehende Server keine Updates per App mehr an und müssen einmal von Hand aktualisiert werden.

| Ordner | Inhalt |
|---|---|
| `lib/core` | Anmeldung, Verschlüsselung, Suche, geplante Nachrichten, KI, Regeln, Geräteanbindung |
| `lib/chats` | Chatliste, Chatansicht, Eingabe, Medien, Sticker, neuer Chat |
| `lib/designs.dart` | Themes. Ein weiteres ist eine Klasse und ein Eintrag in `designs`, `test/theme_test.dart` prüft seine Kontraste |
| `android/.../kotlin` | Hintergrundverbindung, Wecksignal, Benachrichtigungen, Telefonbuch, Anrufe, Anmeldefenster |

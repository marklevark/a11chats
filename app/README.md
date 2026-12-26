# App

Eine Flutter-App für Android und Web. Der Server liefert die Web-Version selbst aus.

```bash
flutter build web --release --no-web-resources-cdn   # Ergebnis nach ../web kopieren
flutter build apk --release --split-per-abi
flutter test
```

Zum Bauen für Android braucht es zusätzlich Rust, weil die Verschlüsselung (vodozemac) daraus übersetzt wird.

Ohne eigene Signatur wird die APK mit dem Testschlüssel deines Rechners signiert. Für Updates über mehrere Rechner hinweg lege `android/key.properties` an:

```properties
storeFile=/pfad/zum/schluessel.jks
storePassword=…
keyAlias=a11chats
keyPassword=…
```

| Ordner | Inhalt |
|---|---|
| `lib/core` | Anmeldung, Verschlüsselung, Suche, geplante Nachrichten, KI, Regeln, Geräteanbindung |
| `lib/chats` | Chatliste, Chatansicht, Eingabe, Medien, Sticker, neuer Chat |
| `android/.../kotlin` | Hintergrundverbindung, Benachrichtigungen, Telefonbuch, Anrufe, Anmeldefenster |

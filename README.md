# A11Chats

Selbst gehosteter Posteingang für mehrere Messenger: WhatsApp, Signal, Google Messages (SMS/RCS), Instagram und LinkedIn in einer App für Android und Web.

> **Status:** Vorabversion. Alle Funktionen sind gebaut und mit Testkonten geprüft, Erfahrung mit echten Konten über längere Zeit fehlt noch. Der Plan steht in [PLAN.md](PLAN.md).

## Funktionen

- Ein Posteingang für alle Netzwerke, mit kombinierbaren Filtern, Labels, Archiv, Anpinnen, Stummschalten und Zurückstellen
- Antworten, Reaktionen, Bearbeiten, Löschen, Medien, Sprachnachrichten, Sticker, GIFs und Umfragen, soweit das jeweilige Netzwerk es erlaubt
- Suche in allen Nachrichten, auch mit Tippfehlern, nach Zeitraum oder nur in Fotos, Dateien und Links
- Infos zu Chats und Gruppen mit Mitgliedern, Medien, Lesezeichen und selbstlöschenden Nachrichten
- Linkvorschauen, soweit das Netzwerk sie mitschickt. Die App ruft dafür keine Seiten auf
- Geplante Nachrichten, Chats derselben Person zusammenfassen
- Benachrichtigungen ohne Google oder andere Push-Dienste
- Kontakte ins Telefonbuch übertragen, Anrufe in der Original-App starten
- Text, Links, Fotos und Dateien aus anderen Apps teilen. Die meistgenutzten Chats stehen direkt im Teilen-Menü von Android
- Sprachnachrichten als Text, Zusammenfassungen und Antwortvorschläge über Groq, nur mit eigenem Schlüssel und nur auf Wunsch
- Farben, Sprechblasen und Hintergründe anpassbar
- Oberfläche auf Englisch und Deutsch, weitere Sprachen sind je eine Datei in `app/lib/l10n`

## Aufbau

Ein Matrix-Server (Synapse) und die mautrix-Bridges laufen in Docker auf eigener Hardware. Die App spricht nur mit diesem Server. Suche, KI und geplante Nachrichten laufen in der App selbst, auf dem Server gibt es keinen Dienst, der mitliest.

## Server einrichten

Voraussetzungen: Linux, Docker mit Compose, `cryptsetup`, `python3`, `openssl` und eine HTTPS-Adresse über einen Tunnel oder Reverse Proxy.

```sh
# 1. Web-App bauen (Anleitung in app/README.md) und nach web/ kopieren
# 2. Server einrichten
./install.sh
```

Das Skript fragt nach Adresse, Benutzername und Passwort, richtet die Verschlüsselung ein und startet alles. Danach startet A11Chats auch nach Neustarts von selbst. Den angezeigten Notfall-Code gut aufheben.

WhatsApp und die anderen Netzwerke werden anschließend in der App verbunden.

**Alter Verlauf:** Die Netzwerke liefern ältere Nachrichten nur beim Verbinden. Bei WhatsApp wird der volle Verlauf angefragt, wie weit er reicht, entscheidet WhatsApp. Das Handy sollte dabei entsperrt und im WLAN sein. Fotos und Sprachnachrichten, die WhatsApp und das Handy schon gelöscht haben, fehlen. Wie weit das Laden ist, steht in der App über der Chatliste und unter „Netzwerke“. Beim Trennen werden die Chats des Netzwerks aus A11Chats entfernt.

Der Proxy lauscht auf `HTTP_BIND`. Den Tunnel oder Reverse Proxy dorthin zeigen lassen, oder `compose.tunnel.yml` nutzen, wenn er selbst in Docker läuft.

**Verschlüsselung:** Alle Daten liegen in einem verschlüsselten Speicher (LUKS2), Nachrichten sind zusätzlich zwischen App und Bridge verschlüsselt. Was das nicht abdeckt, steht in [PLAN.md](PLAN.md) unter 2.1.

## Backup

`install.sh` richtet eine verschlüsselte Sicherung ein, die jede Nacht nach `BACKUP_DIR` läuft. Am besten liegt der Ordner auf einer anderen Festplatte, einstellbar in `.env`. Geöffnet wird sie mit dem Notfall-Code.

```sh
scripts/backup.sh status    # vorhandene Sicherungen
scripts/backup.sh restore   # neueste Sicherung zurückholen
```

Nach einem Totalausfall: auf dem neuen Gerät `install.sh` mit derselben Adresse und demselben Benutzernamen ausführen, `BACKUP_DIR` in `.env` auf die alte Sicherung setzen und `scripts/backup.sh restore` starten. Gefragt wird nach dem alten Notfall-Code, er gilt auch weiterhin für die Sicherung.

## Aktualisieren

```sh
git pull && scripts/setup.sh
```

Die Android-App sucht selbst nach neuen Versionen in den [Releases](https://github.com/tp-97/a11chats/releases) und aktualisiert sich nach einem Tipp, zu finden unter „Einstellungen → App-Update“. Die Suche lässt sich dort abschalten.

## Mitentwickeln

Vor dem ersten Commit die Prüfung gegen Geheimnisse und persönliche Daten einschalten:

```sh
git config core.hooksPath .githooks
```

Eigene Suchmuster (Domain, Name, IP-Adressen) zeilenweise in `.private-patterns` eintragen. Die Datei bleibt lokal.

## Hinweis

A11Chats ist ein unabhängiges Projekt und steht in keiner Verbindung zu den genannten Anbietern. Die Bridges nutzen teils inoffizielle Schnittstellen; Anbieter können Konten einschränken oder sperren.

## Lizenz

[AGPL-3.0](LICENSE)

Die Netzwerk-Logos stammen aus [Simple Icons](https://simpleicons.org) (CC0). Die Marken gehören ihren Inhabern, A11Chats steht mit ihnen in keiner Verbindung.

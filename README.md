# A11Chats

Selbst gehosteter Posteingang für mehrere Messenger: WhatsApp, Signal, Google Messages (SMS/RCS), Instagram und LinkedIn in einer App für Android und Web.

> **Status:** Vorabversion. Alle Funktionen sind gebaut und der Kern ist mit echten Konten geprüft. Was zuletzt dazukam, steht im Plan unter „Stand“. Der Plan steht in [PLAN.md](PLAN.md).

## Funktionen

- Ein Posteingang für alle Netzwerke, mit kombinierbaren Filtern, Labels, Archiv, Anpinnen, Stummschalten und Zurückstellen
- Antworten, Reaktionen, Bearbeiten, Löschen, Medien, Sprachnachrichten, Sticker, GIFs und Umfragen, soweit das jeweilige Netzwerk es erlaubt
- Suche in allen Nachrichten, auch mit Tippfehlern, nach Zeitraum oder nur in Fotos, Dateien und Links. Der Suchindex liegt verschlüsselt auf dem Gerät
- @-Erwähnungen in Gruppen, Benachrichtigungen auf Wunsch nur bei Erwähnung
- Entwürfe, Textbausteine und Mehrfachauswahl von Chats und Nachrichten, im Browser auch Tastenkürzel
- Infos zu Chats und Gruppen mit Mitgliedern, Medien, Lesezeichen und selbstlöschenden Nachrichten
- Linkvorschauen, soweit das Netzwerk sie mitschickt. Die App ruft dafür keine Seiten auf
- Geplante Nachrichten, auch mit Fotos und Dateien. Chats derselben Person zusammenfassen
- Hinweis, wenn ein Netzwerk getrennt ist oder das Backup ausbleibt
- Benachrichtigungen ohne Google oder andere Push-Dienste, auf Wunsch akkusparend über ein leeres Wecksignal von Google
- Kontakte ins Telefonbuch übertragen, Anrufe in der Original-App starten
- Text, Links, Fotos und Dateien aus anderen Apps teilen. Die meistgenutzten Chats stehen direkt im Teilen-Menü von Android
- Sprachnachrichten als Text, Übersetzungen, Zusammenfassungen und Antwortvorschläge über Groq, nur mit eigenem Schlüssel und nur auf Wunsch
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

## Push über Google (freiwillig)

Ohne weiteres Zutun hält die Android-App selbst eine Verbindung zum Server. Das kommt ohne Google aus, braucht aber mehr Akku, und manche Handys beenden die Verbindung trotzdem. Mit einem eigenen, kostenlosen Firebase-Projekt weckt stattdessen Google die App, sobald etwas ankommt.

**Was Google erfährt:** dass A11Chats auf dem Gerät installiert ist, wann ein Signal kommt und die IP-Adressen von Handy und Server. Text, Absender, Netzwerk und Chat stehen nicht im Signal. Die App holt die Nachricht danach direkt vom eigenen Server. Firebase Analytics ist nicht eingebaut.

1. In der [Firebase-Konsole](https://console.firebase.google.com) ein Projekt anlegen, Google Analytics dabei ausschalten.
2. Eine Android-App mit dem Paketnamen `org.a11chats.a11chats` hinzufügen und die `google-services.json` herunterladen. Die weiteren Schritte dort überspringen.
3. Unter „Projekteinstellungen → Dienstkonten“ einen neuen privaten Schlüssel erzeugen. Diese Datei ist geheim.
4. Beide Dateien auf den Server kopieren und dort einschalten:

```sh
scripts/push.sh on google-services.json dienstkonto.json
```

Danach die Schlüsseldatei löschen, eine Kopie liegt im verschlüsselten Speicher. Am Handy ist nichts einzurichten: Die App stellt sich beim nächsten Öffnen um, sobald ein Testsignal angekommen ist. Klappt das nicht oder fehlen die Google-Dienste, bleibt sie bei der eigenen Verbindung. Abschalten lässt es sich je Gerät unter „Einstellungen → Benachrichtigungen“ oder für alle mit `scripts/push.sh off`.

## Backup

`install.sh` richtet eine verschlüsselte Sicherung ein, die jede Nacht nach `BACKUP_DIR` läuft. Am besten liegt der Ordner auf einer anderen Festplatte, einstellbar in `.env`. Geöffnet wird sie mit dem Notfall-Code.

```sh
scripts/backup.sh status    # vorhandene Sicherungen
scripts/backup.sh restore   # neueste Sicherung zurückholen
```

Wann zuletzt gesichert wurde, steht in der App unter „Einstellungen → Backup“. Fällt die Sicherung aus, warnt sie über der Chatliste.

Nach einem Totalausfall: auf dem neuen Gerät `install.sh` mit derselben Adresse und demselben Benutzernamen ausführen, `BACKUP_DIR` in `.env` auf die alte Sicherung setzen und `scripts/backup.sh restore` starten. Gefragt wird nach dem alten Notfall-Code, er gilt auch weiterhin für die Sicherung.

## Aktualisieren

Am einfachsten per App. Einmal auf dem Server einschalten, das Backup muss dafür eingerichtet sein:

```sh
scripts/update.sh on
```

Danach gibt es in der App „Einstellungen → Server-Update“. Der Server macht ein Backup, prüft die Signatur der neuen Version, spielt sie ein und startet neu. Chats, Medien, Schlüssel und `.env` bleiben. Läuft danach etwas nicht, kehrt er von selbst zur vorherigen Version zurück. Eigene Änderungen an den mitgelieferten Dateien gehen beim Update verloren. Was passiert ist, steht in `update.log` im Datenordner.

Die App kann das Update nur anstoßen, und nur mit dem Konto aus `OWNER`. Was eingespielt wird, entscheidet der Server: die neueste Version aus den [Releases](https://github.com/tp-97/a11chats/releases), signiert mit dem Schlüssel aus `config/release-signers` und neuer als die jetzige. Neue Hauptversionen von PostgreSQL gehen nur von Hand.

Ohne App geht es mit `scripts/update.sh now`, aus dem Quellcode mit `git pull && scripts/setup.sh`. Beides nicht mischen, `update.sh` tauscht auch die Dateien im Git-Ordner aus.

Die Android-App sucht selbst nach neuen Versionen in den [Releases](https://github.com/tp-97/a11chats/releases) und aktualisiert sich nach einem Tipp, zu finden unter „Einstellungen → App-Update“. Die Suche lässt sich dort abschalten.

## Mitentwickeln

Vor dem ersten Commit die Prüfung gegen Geheimnisse und persönliche Daten einschalten:

```sh
git config core.hooksPath .githooks
```

Eigene Suchmuster (Domain, Name, IP-Adressen) zeilenweise in `.private-patterns` eintragen. Die Datei bleibt lokal.

GitHub prüft jede Änderung von selbst (`.github/workflows/test.yml`). Vorher am eigenen Rechner in `app/`: `flutter analyze && flutter test`.

## Hinweis

A11Chats ist ein unabhängiges Projekt und steht in keiner Verbindung zu den genannten Anbietern. Die Bridges nutzen teils inoffizielle Schnittstellen; Anbieter können Konten einschränken oder sperren.

## Lizenz

[AGPL-3.0](LICENSE)

Die Netzwerk-Logos stammen aus [Simple Icons](https://simpleicons.org) (CC0). Die Marken gehören ihren Inhabern, A11Chats steht mit ihnen in keiner Verbindung.

# Serveranleitung

[English](server.md) · [Zurück zur Übersicht](../README.de.md)

- [Einrichten](#einrichten)
- [Telegram und Discord](#telegram-und-discord)
- [Alter Verlauf](#alter-verlauf)
- [Verschlüsselung](#verschlüsselung)
- [Push über Google](#push-über-google-freiwillig)
- [Backup](#backup)
- [Aktualisieren](#aktualisieren)

## Einrichten

Voraussetzungen: Linux, Docker mit Compose, `cryptsetup`, `python3`, `openssl` und eine HTTPS-Adresse über einen Tunnel oder Reverse Proxy. Das Skript läuft als normaler Benutzer und fragt über `sudo` nach dem Linux-Passwort.

Das Server-Paket aus den [Releases](https://github.com/tp-97/a11chats/releases/latest) enthält die fertige Web-App:

```sh
mkdir a11chats
tar -xzf a11chats-*-server.tar.gz -C a11chats
cd a11chats
./install.sh
```

Aus dem Quellcode geht es auch. Dann zuerst die Web-App bauen ([app/README.md](../app/README.md)), nach `web/` kopieren und danach `./install.sh` starten.

Das Skript fragt nach Adresse, Benutzername und Passwort (mindestens 12 Zeichen), richtet die Verschlüsselung ein und startet alles. Die Adresse lässt sich später nicht mehr ändern. Danach startet A11Chats auch nach Neustarts von selbst. Den angezeigten Notfall-Code gut aufheben. Die Skripte sprechen Deutsch, wenn die Systemsprache (`LANG`) deutsch ist, sonst Englisch. Für Deutsch auf einem englischen System: `LANG=de_DE.UTF-8 ./install.sh`.

Der Proxy lauscht auf `HTTP_BIND`. Den Tunnel oder Reverse Proxy dorthin zeigen lassen, oder `compose.tunnel.yml` nutzen, wenn er selbst in Docker läuft. Alle Einstellungen stehen in `.env`, erklärt in [.env.example](../.env.example).

WhatsApp und die anderen Netzwerke werden anschließend in der App verbunden. Telegram und Discord müssen vorher eingeschaltet werden. Je Netzwerk sind mehrere Konten möglich, jedes behält seine eigenen Chats.

## Telegram und Discord

Beide laufen erst, wenn man sie auf dem Server einschaltet. Danach erscheinen sie in der App unter „Netzwerke“ zum Verbinden.

**Telegram** verlangt einen eigenen, kostenlosen API-Schlüssel. Auf [my.telegram.org/apps](https://my.telegram.org/apps) mit der Telefonnummer anmelden, eine App mit beliebigem Namen anlegen und `api_id` und `api_hash` bereithalten. Das Skript fragt danach:

```sh
scripts/network.sh on telegram
```

**Discord** ist experimentell. Die Bridge dafür ist eine Vorabversion, die sich täglich ändern kann. Außerdem verbieten die Regeln von Discord, ein normales Konto über andere Programme zu nutzen. Sperren sind selten, aber möglich. Am sichersten ist es, nur Direktnachrichten und wenige Server zu nutzen.

```sh
scripts/network.sh on discord
```

Direktnachrichten kommen nach dem Verbinden von selbst. Welche Server dazukommen, wählt man in der App unter „Netzwerke → Discord → Server auswählen“. In Umfragen von Discord lässt sich nur das Ergebnis sehen, abstimmen geht dort nicht.

Zum Ausschalten in der App trennen, dann `scripts/network.sh off telegram` oder `off discord`. Was gerade läuft, zeigt `scripts/network.sh status`.

## Alter Verlauf

Die Netzwerke liefern ältere Nachrichten nur beim Verbinden. Bei WhatsApp wird der volle Verlauf angefragt, wie weit er reicht, entscheidet WhatsApp. Das Handy sollte dabei entsperrt und im WLAN sein. Fotos und Sprachnachrichten, die WhatsApp und das Handy schon gelöscht haben, fehlen. Wie weit das Laden ist, steht in der App über der Chatliste und unter „Netzwerke“.

Bei Telegram, Messenger und Instagram kommen je Chat die letzten 200 Nachrichten, bei Discord die letzten 100. Für verschlüsselte Chats im Messenger fragt die App beim Verbinden nach der PIN für den sicheren Speicher.

Beim Trennen eines Kontos werden seine Chats aus A11Chats entfernt.

## Verschlüsselung

Alle Daten liegen in einem verschlüsselten Speicher (LUKS2), Nachrichten und Medien sind zusätzlich zwischen App und Bridge verschlüsselt. Das hat Grenzen:

- Wer Administratorrechte auf dem laufenden Server hat, kommt an die Daten.
- Der Server öffnet den Speicher beim Start selbst. Wird das ganze Gerät gestohlen, schützt nur noch das Linux-Passwort.
- Ohne Sicherheitschip (TPM 2.0) liegt der Schlüssel auf der Systemplatte. Das Skript warnt in diesem Fall.
- Kontaktnamen, Gruppennamen, Zeitpunkte und Reaktionen sind in Matrix nicht Ende-zu-Ende verschlüsselt. Ein Tunnel-Anbieter, bei dem TLS endet, kann sie technisch sehen, ebenso Zugangsdaten beim Verbinden von Instagram, LinkedIn, Google, Messenger, Telegram und Discord.
- Normale Chats bei Telegram, Instagram, LinkedIn und Discord kann auch der Anbieter selbst lesen, das ändert A11Chats nicht. Geheime Chats von Telegram bleiben auf dem Handy und erscheinen hier nicht.
- Für die Karte zu einem Standort lädt die Android-App Bilder von OpenStreetMap, sobald die Nachricht zu sehen ist. OpenStreetMap erfährt dabei die IP-Adresse des Handys und ungefähr, welche Gegend gezeigt wird. Die Web-App holt sie über deinen Server. OpenStreetMap erfährt dann dessen IP-Adresse, aber nicht seinen Namen.
- Linkvorschauen und Kartenbilder kann ein Browser nicht selbst laden, deshalb ruft sie dein Server für die Web-App ab. Dabei sieht er die Links, die du dort schreibst, und ungefähr, welche Gegend eine Karte zeigt. Ein Tunnel-Anbieter, bei dem TLS endet, könnte das ebenfalls sehen. Der Server speichert und protokolliert davon nichts. Die Android-App lädt beides direkt.
- Der Auslagerungsspeicher des Servers liegt außerhalb und sollte ebenfalls verschlüsselt werden.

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

### Server

Am einfachsten per App. Einmal auf dem Server einschalten, das Backup muss dafür eingerichtet sein:

```sh
scripts/update.sh on
```

Danach gibt es in der App „Einstellungen → Server-Update“. Der Server macht ein Backup, prüft die Signatur der neuen Version, spielt sie ein und startet neu. Chats, Medien, Schlüssel und `.env` bleiben. Läuft danach etwas nicht, kehrt er von selbst zur vorherigen Version zurück. Eigene Änderungen an den mitgelieferten Dateien gehen beim Update verloren. Was passiert ist, steht in `update.log` im Datenordner.

Die App kann das Update nur anstoßen, und nur mit dem Konto aus `OWNER`. Was eingespielt wird, entscheidet der Server: die neueste Version aus den [Releases](https://github.com/tp-97/a11chats/releases), signiert mit dem Schlüssel aus `config/release-signers` und neuer als die jetzige. Neue Hauptversionen von PostgreSQL gehen nur von Hand.

Ohne App geht es mit `scripts/update.sh now`, aus dem Quellcode mit `git pull && scripts/setup.sh`. Beides nicht mischen, `update.sh` tauscht auch die Dateien im Git-Ordner aus.

### Android-App

Die App sucht selbst nach neuen Versionen in den [Releases](https://github.com/tp-97/a11chats/releases) und aktualisiert sich nach einem Tipp, zu finden unter „Einstellungen → App-Update“. Die Suche lässt sich dort abschalten.

# a11chats

Selbst gehosteter Posteingang für mehrere Messenger: WhatsApp, Signal, Google Messages (SMS/RCS), Instagram und LinkedIn in einer App für Android und Web.

> **Status:** früher Entwicklungsstand. Der Server mit allen fünf Bridges startet. Die App ist im Aufbau, Backups fehlen noch. Der Plan steht in [PLAN.md](PLAN.md).

## Aufbau

Ein Matrix-Server (Synapse) und die mautrix-Bridges laufen in Docker auf eigener Hardware. Dazu kommen eine eigene App und ein kleiner Dienst für zeitversetztes Senden und Transkription.

## Server einrichten

Voraussetzungen: Linux, Docker mit Compose, `cryptsetup`, `python3`, `openssl` und eine HTTPS-Adresse über einen Tunnel oder Reverse Proxy.

```sh
./install.sh
```

Das Skript fragt nach Adresse, Benutzername und Passwort, richtet die Verschlüsselung ein und startet alles. Danach startet a11chats auch nach Neustarts von selbst. Den angezeigten Notfall-Code gut aufheben.

WhatsApp und die anderen Netzwerke werden anschließend in der App verbunden.

Der Proxy lauscht auf `HTTP_BIND`. Den Tunnel oder Reverse Proxy dorthin zeigen lassen, oder `compose.tunnel.yml` nutzen, wenn er selbst in Docker läuft.

**Verschlüsselung:** Alle Daten liegen in einem verschlüsselten Speicher (LUKS2), Nachrichten sind zusätzlich zwischen App und Bridge verschlüsselt. Was das nicht abdeckt, steht in [PLAN.md](PLAN.md) unter 2.1.

## Mitentwickeln

Vor dem ersten Commit die Prüfung gegen Geheimnisse und persönliche Daten einschalten:

```sh
git config core.hooksPath .githooks
```

Eigene Suchmuster (Domain, Name, IP-Adressen) zeilenweise in `.private-patterns` eintragen. Die Datei bleibt lokal.

## Hinweis

a11chats ist ein unabhängiges Projekt und steht in keiner Verbindung zu den genannten Anbietern. Die Bridges nutzen teils inoffizielle Schnittstellen; Anbieter können Konten einschränken oder sperren.

## Lizenz

[AGPL-3.0](LICENSE)

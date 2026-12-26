# a11chats

Selbst gehosteter Posteingang für mehrere Messenger: WhatsApp, Signal, Google Messages (SMS/RCS), Instagram und LinkedIn in einer App für Android und Web.

> **Status:** früher Entwicklungsstand. Der Server mit WhatsApp-Bridge startet; eigene App, weitere Netzwerke und Backups fehlen noch. Der Plan steht in [PLAN.md](PLAN.md).

## Aufbau

Ein Matrix-Server (Synapse) und die mautrix-Bridges laufen in Docker auf eigener Hardware. Dazu kommen eine eigene App und ein kleiner Dienst für zeitversetztes Senden und Transkription.

## Server einrichten

Voraussetzungen: Linux, Docker mit Compose, `cryptsetup`, `python3`, `openssl` und eine HTTPS-Adresse über einen Tunnel oder Reverse Proxy.

```sh
cp .env.example .env         # anpassen, vor allem SERVER_NAME und OWNER
scripts/vault.sh create      # verschlüsselten Tresor anlegen
scripts/setup.sh             # Konfiguration erzeugen und starten
scripts/create-user.sh       # Konto anlegen
```

Nach einem Neustart des Servers: `scripts/vault.sh open`

Der Proxy lauscht auf `HTTP_BIND`. Den Tunnel oder Reverse Proxy dorthin zeigen lassen, oder `compose.tunnel.yml` nutzen, wenn er selbst in Docker läuft.

**Verschlüsselung:** Laufzeitdaten liegen in einem LUKS2-Tresor, Nachrichten sind zusätzlich zwischen App und Bridge verschlüsselt. Was das nicht abdeckt, steht in [PLAN.md](PLAN.md) unter 2.1.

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

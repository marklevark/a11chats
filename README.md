# a11chats

Selbst gehosteter Posteingang für mehrere Messenger: WhatsApp, Signal, Google Messages (SMS/RCS), Instagram und LinkedIn in einer App für Android und Web.

> **Status:** Planung. Es gibt noch nichts zum Installieren. Der Umsetzungsplan steht in [PLAN.md](PLAN.md).

## Aufbau

Ein Matrix-Server (Synapse) und die mautrix-Bridges laufen in Docker auf eigener Hardware. Dazu kommen eine eigene App und ein kleiner Dienst für zeitversetztes Senden und Transkription.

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

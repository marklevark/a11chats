# a11chats – Umsetzungsplan

Stand: 26.12.2026

## 1. Ziel

Ein selbst gehosteter Posteingang für WhatsApp, Signal, Google Messages (SMS/RCS), Instagram und LinkedIn. Der Server läuft in Docker auf dem N150, dazu kommt eine eigene App für Android und Web. Ein Nutzer pro Installation. Der Code wird als Open Source veröffentlicht.

**Nicht enthalten:** andere Netzwerke, Erinnerungen (D2), Inkognito (D3), eigene App-Icons zum Umschalten (D5), Anrufe innerhalb der App.

## 2. Architektur

```
WhatsApp  Signal  Google Messages  Instagram  LinkedIn
    |        |           |             |          |
    +--------+----- mautrix-Bridges ---+----------+
                         |
                  Synapse (Matrix) ---- PostgreSQL
                    |          |
                    |      a11-Dienst ---- Groq API
                    |          |
                    +-- App ---+
                 Android / Web
```

| Baustein | Wahl | Grund |
|---|---|---|
| Matrix-Server | Synapse + PostgreSQL | ausgereift, bringt eine Volltextsuche mit |
| Bridges | mautrix: whatsapp, signal, gmessages, meta, linkedin | alle aktiv gepflegt, gemeinsame API für Login, Kontakte und neue Chats |
| Push | eigene Verbindung der App zum Server | keine Zusatz-App, kein Firebase |
| App | Flutter + Matrix Dart SDK | eine Codebasis für Android und Web |
| a11-Dienst | kleiner eigener Server-Dienst | Zeitplanung, Transkription, KI, Automationen |
| Zugriff | HTTPS über Tunnel oder Reverse Proxy | auf dem Handy ist nichts einzurichten |
| Backup | restic, Zielordner über `BACKUP_DIR` frei wählbar | verschlüsselt und inkrementell |

### Grundsatzentscheidungen

1. **Verschlüsselung in zwei Schichten.** Details in Abschnitt 2.1.
2. **Keine Föderation.** Der Server spricht nicht mit anderen Matrix-Servern.
3. **Der Matrix-Servername ist endgültig.** Er lässt sich später nicht ändern, ohne neu aufzusetzen.
4. **Zustand liegt auf dem Server.** Labels, Archiv, Pins, zusammengeführte Personen und Themes sind auf allen Geräten gleich.
5. **Lizenz:** a11chats erscheint unter AGPL-3.0, passend zum Matrix Dart SDK.
6. **Keine persönlichen Daten im Repo.** Domain, Adressen und Schlüssel stehen nur in `.env`. Eine Prüfung vor jedem Commit blockiert Treffer.
7. **Eigenes Compose-Projekt.** Vorhandene Container auf dem Server bleiben unberührt.

### 2.1 Verschlüsselung

| Schicht | Schützt vor | Umsetzung |
|---|---|---|
| Verschlüsselter Speicher (LUKS2) | Diebstahl oder Weitergabe der Festplatte | wird bei der Installation automatisch angelegt, der Schlüssel liegt im Sicherheitschip (TPM 2.0) und öffnet den Speicher nach jedem Neustart selbst |
| Ende-zu-Bridge | Mitlesen durch Tunnel-Anbieter, Klartext in der Datenbank | Nachrichten und Medien sind zwischen App und Bridge verschlüsselt |
| Backup (restic) | Zugriff auf die Backup-Platte | eigenes Passwort |

**Grenzen:**
- Wer Administratorrechte auf dem laufenden Server hat, kommt an die Daten.
- Wird das ganze Gerät gestohlen, startet es und öffnet den Speicher selbst. Dann schützt nur noch das Linux-Passwort des Servers.
- Ohne Sicherheitschip liegt der Schlüssel auf der Systemplatte. Das Setup warnt in diesem Fall.
- Zugangsdaten beim Verbinden von Instagram, LinkedIn und Google laufen durch den Tunnel und sind dort technisch sichtbar.
- Metadaten wie Kontaktnamen, Gruppennamen, Zeitpunkte und Reaktionen sind in Matrix nicht Ende-zu-Ende verschlüsselt. Ein Tunnel-Anbieter, bei dem TLS endet, kann sie technisch sehen.
- Der Auslagerungsspeicher des Servers liegt außerhalb des verschlüsselten Speichers und sollte ebenfalls verschlüsselt werden.

### 2.2 Anmeldung in der App

Nur Serveradresse, Benutzername und Passwort. Die App leitet aus dem Passwort zwei getrennte Schlüssel ab: einen für die Anmeldung und einen für die Nachrichten-Schlüssel. Das eigentliche Passwort verlässt das Gerät nicht.

### 2.3 Netzwerke in der App verbinden

Alles läuft über den Bildschirm „Netzwerke“ in Android- und Web-App, nie über die Kommandozeile. Die App spricht dafür die Login-Schnittstelle der Bridges an (`/_a11/connect/<netzwerk>/`), geschützt durch das eigene Login.

| Netzwerk | Android-App | Web-App |
|---|---|---|
| WhatsApp | Nummer eingeben, Code in WhatsApp bestätigen | QR-Code scannen |
| Signal | QR-Code auf einem zweiten Bildschirm nötig | QR-Code scannen |
| Google Messages | Google-Anmeldung in der App | nicht möglich, bitte Android-App |
| Instagram | Benutzername und Passwort | Benutzername und Passwort |
| LinkedIn | E-Mail und Passwort | E-Mail und Passwort |

## 3. Umsetzung der Funktionen

### Posteingang (B1–B9)

| Nr. | Umsetzung |
|---|---|
| B1 | Eine Chatliste, kleines Netzwerk-Symbol am Avatar |
| B2 | Filter-Chips: Alle, Ungelesen, Gruppen, je Netzwerk, je Label |
| B3 | Matrix-Tag für Favoriten |
| B4 | Archiv per Wischen; Einstellung, ob neue Nachrichten den Chat zurückholen |
| B5 | Eigene Matrix-Tags mit Name und Farbe |
| B6 | Ungelesen-Markierung über Matrix |
| B7 | Push-Regeln: 8 Stunden, 1 Woche, immer |
| B8 | „Person“ fasst mehrere Chats zusammen: gemeinsamer Verlauf, Netzwerk beim Senden wählbar. Vorschläge anhand gleicher Telefonnummer, Bestätigung immer durch dich |
| B9 | Eigener Suchindex im a11-Dienst (im verschlüsselten Speicher), da der Matrix-Server nur Verschlüsseltes sieht; Filter nach Person, Netzwerk, Zeitraum |

### Nachrichten (C1–C11)

| Funktion | WhatsApp | Signal | SMS/RCS | Instagram | LinkedIn |
|---|---|---|---|---|---|
| Text, Medien, Reaktionen | ja | ja | Reaktionen nur RCS | ja | ja |
| Antworten (Zitat) | ja | ja | nur RCS | ja | nicht beim Senden |
| Bearbeiten | testen | ja | nein | testen | ja |
| Für alle löschen | ja | ja | nein, nur eigenes Gerät | ja | ja |
| Sprachnachricht senden | testen | ja | testen | ja | nein |
| Umfragen | ja | ja | nein | testen | nein |
| Sticker senden | testen | ja | nein | testen | nein |

Die App blendet aus, was ein Netzwerk nicht kann. „Testen“ heißt: Die Bridge-Dokumentation ist dazu nicht eindeutig, wir prüfen es in Phase 1.

- **C5 GIFs:** Der Anbieter für die GIF-Suche ist noch offen.
- **C9 Neue Chats:** Suche im Telefonbuch und über die Kontakt-API der Bridges. Bei LinkedIn eventuell nur aus bestehenden Chats.
- **C10 Verlauf:** Wie viel ankommt, bestimmt das jeweilige Netzwerk. Signal am knappsten einplanen.

### Anrufe (C11)

| Netzwerk | Verhalten des Anruf-Knopfs |
|---|---|
| WhatsApp, Signal | startet den Anruf in der Original-App, sofern die Nummer im Telefonbuch steht; sonst öffnet sich dort der Chat |
| Google Messages | öffnet die Telefon-App mit der Nummer |
| Instagram, LinkedIn | öffnet Chat oder Profil in der Original-App |

Eingehende Anrufe klingeln weiter in der Original-App. Die Apps bleiben also installiert; dort werden nur die Nachrichten-Benachrichtigungen abgeschaltet.

### Zeitversetzt senden (D1)

Der a11-Dienst ist als eigenes, verifiziertes Gerät angemeldet. Er speichert geplante Nachrichten und sendet sie, auch wenn das Handy aus ist. Geplantes lässt sich ansehen, ändern und löschen. Schlägt das Senden fehl, kommt eine Benachrichtigung.

### Transkription (D4)

- Groq mit `whisper-large-v3-turbo`, laut Groq 0,04 $ pro Stunde Audio, bis 25 MB je Datei im kostenlosen Tarif
- Knopf an der Sprachnachricht, Automatik pro Chat zuschaltbar
- Transkripte werden gespeichert und sind durchsuchbar
- **Datenschutz:** Das Audio verlässt dein Netz. Vor dem Start in den Groq-Einstellungen „Zero Data Retention“ prüfen. Der Dienst wird so gebaut, dass später ein lokales Whisper-Modell einsetzbar ist.

### KI und Automationen (E7)

- Zusammenfassung ungelesener Nachrichten, Antwortvorschläge, einfache Regeln (z. B. Label setzen)
- Standardmäßig aus, Freigabe pro Chat
- Die KI sendet nie selbstständig

### Kontakte ins Telefonbuch (Zusatzwunsch)

- Eigenes Konto „a11chats“ in den Android-Kontakten. Deine vorhandenen Kontakte werden nie verändert, und alles lässt sich mit einem Schritt entfernen.
- Android führt Einträge mit gleicher Nummer selbst zusammen
- Übertragen werden Name, Nummer, Bild und Netzwerk
- Standard: nur Personen mit Direktchat, keine Gruppenmitglieder
- **Grenze:** Instagram und LinkedIn liefern in der Regel keine Telefonnummer. Dort entsteht ein Eintrag mit Profil-Link, einzeln abschaltbar. Auch WhatsApp und Signal können Nummern verbergen.
- Nur auf Android, nicht in der Web-Version

## 4. Oberfläche und Themes

Vertrauter Messenger-Aufbau, damit keine Umgewöhnung nötig ist, mit eigenständiger Gestaltung (Name, Farben, Icons, Blasenform, Hintergründe).

- **Startansicht:** Suche oben, Filter-Chips, Chatliste, Knopf für neuen Chat unten rechts
- **Navigation unten:** Chats, Personen, Geplant, Einstellungen
- **Chat:** Sprechblasen links und rechts, Datumstrenner, Häkchen, Eingabezeile mit Anhang und Mikrofon
- **Gesten:** Wischen zum Antworten oder Archivieren, langes Drücken für Reaktionen
- **Web:** Chatliste links, Chat rechts

**Anpassbar:** hell, dunkel, OLED-Schwarz, System; Akzentfarbe; Android-Systemfarben; Blasenfarben je Netzwerk; Blasenform; Hintergrund global und pro Chat; Schriftgröße; Listendichte. Themes lassen sich speichern und exportieren.

Barrierefreiheit: ausreichender Kontrast auch bei eigenen Farben, große Tippflächen, TalkBack-Beschriftungen.

## 5. Phasen

### Phase 0 – Vorbereitung
- Server geprüft: genug RAM und Speicher, Docker und Compose vorhanden (erledigt)
- Repo mit Lizenz und Datenschutz-Prüfung angelegt (erledigt)
- Servername und Zugriffsweg festgelegt (erledigt)

### Phase 1 – Server und Bridges
- Docker Compose mit Synapse, PostgreSQL, allen fünf Bridges und Proxy (gebaut und mit Testdaten geprüft)
- Ein Installationsbefehl mit automatischer Verschlüsselung (gebaut, vollständiger Test mit Administratorrechten offen)
- Verbinden aus der App heraus (Schnittstelle geprüft, echte Konten offen)
- Übergangsweise FluffyChat als fertige App (E1)
- Funktionstabelle aus Abschnitt 3 real durchtesten
- Backup einrichten und eine Wiederherstellung testen (E6)

**Fertig, wenn:** Nachrichten in allen fünf Netzwerken in beide Richtungen laufen und ein Backup erfolgreich zurückgespielt wurde.

### Phase 2 – App-Grundgerüst
- Designentwurf der wichtigsten Ansichten zur Freigabe
- Login, Chatliste, Chat, Medien, Sprachnachrichten, Push
- Theme-System von Anfang an
- B1–B3, B6, B7, C1–C4, C7, C8, C10

**Fertig, wenn:** die eigene App FluffyChat im Alltag ersetzt.

### Phase 3 – Komfort
- B4, B5, B9, C5, C6, C9
- Anruf-Weiterleitung (C11)
- Kontakte ins Telefonbuch
- Web-Version

### Phase 4 – a11-Dienst
- Zeitversetzt senden (D1)
- Transkription (D4)

### Phase 5 – Fortgeschritten
- Personen zusammenführen (B8)
- KI-Funktionen und Automationen (E7)

B8 kommt bewusst spät: Es ist die aufwendigste Funktion und braucht einen stabilen Chatverlauf als Basis.

## 6. Risiken

| Risiko | Gegenmaßnahme |
|---|---|
| Instagram oder LinkedIn sperrt das Konto oder verlangt eine Bestätigung | zuletzt anbinden, keine Massenaktionen, Zugang zur Original-App behalten |
| WhatsApp geht gegen inoffizielle Clients vor | normale Nutzung, Handy bleibt Hauptgerät |
| Bridge fällt nach Änderung beim Anbieter aus | Statusprüfung mit Push-Meldung, Original-Apps behalten |
| Update macht etwas kaputt | feste Versionen, Backup vor jedem Update |
| Festplatte fällt aus | Backup auf einer zweiten Festplatte |
| Ganzes Gerät fällt aus oder wird gestohlen | durch ein Backup im selben Gerät nicht abgedeckt; zusätzliche Kopie außerhalb empfohlen |
| Android beendet die Verbindung im Hintergrund | App fragt beim ersten Start einmal nach der Ausnahme von der Akku-Optimierung |
| Mainboard oder Sicherheitschip defekt | Notfall-Code öffnet den Speicher; bei der Installation außerhalb des Servers aufheben |
| Anmeldung ist aus dem Internet erreichbar | Registrierung aus, Verwaltungs-API gesperrt, Anmeldeversuche begrenzt, langes Passwort |
| Zugangsdaten gelangen in Git oder Chat | `.env` nur auf dem Server, von Git ausgeschlossen |

## 7. Anpassbar für eigene Installationen

Alles steht in `.env`: Adresse, Benutzername, Datenordner, Größe und Ort des verschlüsselten Speichers, Backup-Ordner, lokaler Port und das Netzwerk eines vorhandenen Tunnels. Die Vorgaben funktionieren ohne zweite Festplatte und ohne bestimmten Anbieter.

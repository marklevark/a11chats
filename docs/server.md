# Server guide

[Deutsch](server.de.md) · [Back to the overview](../README.md)

- [Setup](#setup)
- [Telegram and Discord](#telegram-and-discord)
- [Message history](#message-history)
- [Encryption](#encryption)
- [Push via Google](#push-via-google-optional)
- [Backup](#backup)
- [Updates](#updates)

## Setup

You need Linux, Docker with Compose, `cryptsetup`, `python3`, `openssl` and an HTTPS address through a tunnel or reverse proxy. Run the script as a regular user. It asks for your Linux password through `sudo`.

The server package from the [releases](https://github.com/tp-97/a11chats/releases/latest) includes the web app, ready to use:

```sh
mkdir a11chats
tar -xzf a11chats-*-server.tar.gz -C a11chats
cd a11chats
./install.sh
```

You can also install from source. Build the web app first ([app/README.md](../app/README.md), in German), copy it to `web/`, then run `./install.sh`.

The script asks for an address, a username and a password (at least 12 characters), sets up encryption and starts everything. The address can't be changed later. From then on, A11Chats also starts by itself after a reboot. Keep the recovery code in a safe place. The scripts use English, or German if the system language (`LANG`) is German.

The proxy listens on `HTTP_BIND`. Point your tunnel or reverse proxy there, or use `compose.tunnel.yml` if it runs in Docker itself. All settings are in `.env`, see [.env.example](../.env.example).

After that, connect WhatsApp and the other networks in the app. Telegram and Discord have to be turned on first. You can add several accounts per network, each one keeps its own chats.

## Telegram and Discord

Both only run once you turn them on on the server. After that, you can connect them in the app under “Networks”.

**Telegram** requires your own free API key. Sign in at [my.telegram.org/apps](https://my.telegram.org/apps) with your phone number, create an app with any name, and have `api_id` and `api_hash` ready. The script asks for them:

```sh
scripts/network.sh on telegram
```

**Discord** is experimental. Its bridge is a preview that can change any day. Discord's rules also forbid using a normal account through other programs. Bans are rare but possible. The safest way is to use only direct messages and a few servers.

```sh
scripts/network.sh on discord
```

Direct messages arrive by themselves once connected. You choose the servers in the app under “Networks → Discord → Choose servers”. Discord polls only show their results, you can't vote in them.

To turn a network off, disconnect it in the app, then run `scripts/network.sh off telegram` or `off discord`. `scripts/network.sh status` shows what is running.

## Message history

The networks only deliver older messages while you connect them. For WhatsApp, A11Chats asks for the full history, but WhatsApp decides how far back it goes. Keep your phone unlocked and on Wi-Fi during this time. Photos and voice messages that WhatsApp and your phone have already deleted will be missing. The app shows the progress above the chat list and under “Networks”.

Telegram, Messenger and Instagram deliver the last 200 messages of each chat, Discord the last 100. For encrypted Messenger chats, the app asks for your secure storage PIN while connecting.

When you disconnect an account, its chats are removed from A11Chats.

## Encryption

All data is stored in an encrypted volume (LUKS2). Messages and media are also encrypted between the app and the bridges. This has limits:

- Anyone with administrator rights on the running server can get to the data.
- The server unlocks the volume by itself when it starts. If the whole machine is stolen, only its Linux password protects the data.
- Without a security chip (TPM 2.0), the key is stored on the system disk. The script warns you in that case.
- Matrix doesn't encrypt contact names, group names, times and reactions end to end. A tunnel provider that terminates TLS could technically see them, and also your credentials while you connect Instagram, LinkedIn, Google, Messenger, Telegram or Discord.
- Telegram, Instagram, LinkedIn and Discord can read normal chats themselves. A11Chats doesn't change that. Secret chats in Telegram stay on your phone and don't appear here.
- For the map of a location, the Android app loads images from OpenStreetMap as soon as the message is visible. OpenStreetMap learns your phone's IP address and roughly which area is shown. The web app gets them through your server, so OpenStreetMap learns your server's IP address instead, but not its name.
- A browser can't load link previews and map images by itself, so your server fetches them for the web app. While it does, it sees the links you write there and roughly which area a map shows, and so could a tunnel provider that terminates TLS. The server doesn't store or log them. The Android app loads both directly.
- The server's swap space is outside the encrypted volume and should be encrypted as well.

## Push via Google (optional)

By default, the Android app keeps its own connection to the server. This works without Google but uses more battery, and some phones close the connection anyway. With your own free Firebase project, Google wakes the app when something arrives.

**What Google learns:** that A11Chats is installed on the device, when a signal is sent, and the IP addresses of your phone and server. The signal doesn't contain text, sender, network or chat. The app then gets the message directly from your server. Firebase Analytics is not included.

1. Create a project in the [Firebase console](https://console.firebase.google.com) and turn off Google Analytics.
2. Add an Android app with the package name `org.a11chats.a11chats` and download `google-services.json`. Skip the remaining steps there.
3. Under “Project settings → Service accounts”, generate a new private key. Keep this file secret.
4. Copy both files to the server and turn push on:

```sh
scripts/push.sh on google-services.json service-account.json
```

Then delete the key file. A copy is kept in the encrypted volume. There is nothing to set up on the phone: the app switches over the next time you open it, once a test signal has arrived. If that fails or Google services are missing, it keeps its own connection. You can turn push off per device under “Settings → Notifications”, or for everyone with `scripts/push.sh off`.

## Backup

`install.sh` sets up an encrypted backup that runs every night and is stored in `BACKUP_DIR`. Ideally, this folder is on another disk. You can change it in `.env`. The recovery code opens the backup.

```sh
scripts/backup.sh status    # list backups
scripts/backup.sh restore   # restore the latest backup
```

The app shows the time of the last backup under “Settings → Backup” and warns above the chat list if backups stop.

After a total loss, run `install.sh` on the new machine with the same address and username, set `BACKUP_DIR` in `.env` to the old backup and run `scripts/backup.sh restore`. It asks for the old recovery code, which stays valid for the backup.

## Updates

### Server

The easiest way is from the app. Turn it on once on the server. The backup has to be set up first:

```sh
scripts/update.sh on
```

The app then shows “Settings → Server update”. The server makes a backup, checks the signature of the new version, installs it and restarts. Chats, media, keys and `.env` are kept. If something doesn't run afterwards, the server returns to the previous version by itself. Your own changes to the included files are lost in an update. `update.log` in the data folder records what happened.

The app can only request an update, and only from the account set in `OWNER`. The server decides what gets installed: the latest version from the [releases](https://github.com/tp-97/a11chats/releases), signed with the key in `config/release-signers` and newer than the current one. New major versions of PostgreSQL have to be installed by hand.

Without the app, use `scripts/update.sh now`, or `git pull && scripts/setup.sh` if you installed from source. Don't mix the two, because `update.sh` also replaces the files in the Git folder.

### Android app

The app looks for new versions in the [releases](https://github.com/tp-97/a11chats/releases) and updates after one tap, under “Settings → App update”. You can turn the check off there.

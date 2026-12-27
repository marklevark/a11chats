# Contributing

Thanks for your interest in A11Chats! Issues and pull requests are welcome in English or German.

## Reporting a bug

Please [open an issue](https://github.com/tp-97/a11chats/issues/new/choose) and name the app version, the network and the steps that lead to the problem. Remove chat contents, names, phone numbers, server addresses and keys from logs and screenshots first.

For larger changes, open an issue before you start, so we can agree on the direction.

## Working on the code

| Folder | Contents |
|---|---|
| [`app/`](app) | Flutter app for Android and the web, see [app/README.md](app/README.md) |
| [`config/`](config) | Proxy configuration and extensions for the Matrix server |
| [`scripts/`](scripts) | Setup, backup, updates and releases |
| [`docs/`](docs) | Server guide and images |

Turn on the check for secrets and personal data before your first commit:

```sh
git config core.hooksPath .githooks
```

Add your own search patterns (domain, name, IP addresses) to `.private-patterns`, one per line. The file stays on your machine.

Run the tests before you open a pull request:

```sh
cd app
flutter analyze
flutter test
```

GitHub runs the same checks on every pull request, along with a web build and checks for the server scripts.

Code comments are in German. Texts in the app are written in English with `tr()` and translated in [`app/lib/l10n`](app/lib/l10n), one file per language.

If a change is visible in the screenshots, `scripts/screenshots.sh` renders them again with made-up chats.

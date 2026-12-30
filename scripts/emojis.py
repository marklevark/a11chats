#!/usr/bin/env python3
"""Schreibt app/lib/l10n/emojis.dart: alle Emojis mit Namen und Suchwörtern je Sprache.

Die Daten kommen von Unicode. Für eine neue Sprache der App reicht ihr Kürzel in LANGUAGES.
VERSION bleibt absichtlich hinter der neuesten: Was ältere Handys nicht kennen, zeigen sie als leeres Kästchen.
Aufruf: scripts/emojis.py
"""
import json
import re
import urllib.request
from pathlib import Path

VERSION = "15.1"
CLDR = "48.0.0"
LANGUAGES = ["en", "de"]
TARGET = Path(__file__).resolve().parent.parent / "app/lib/l10n/emojis.dart"
TONES = "\U0001F3FB\U0001F3FC\U0001F3FD\U0001F3FE\U0001F3FF"


def load(url):
    with urllib.request.urlopen(url, timeout=60) as r:
        return r.read().decode()


def plain(s):
    return s.replace("\ufe0f", "")


def emojis():
    """Gruppen mit ihren Emojis und zu jedem Emoji die Vorlage, in der ~ für den Hautton steht."""
    groups, toned, name = {}, {}, None
    for line in load(f"https://unicode.org/Public/emoji/{VERSION}/emoji-test.txt").splitlines():
        if line.startswith("# group: "):
            name = line[9:]
        if "; fully-qualified" not in line:
            continue
        e = "".join(chr(int(c, 16)) for c in line.split(";")[0].split())
        used = {c for c in e if c in TONES}
        if not used:
            groups.setdefault(name, []).append(e)
        elif used == {TONES[0]}:
            template = e.replace(TONES[0], "~")
            toned.setdefault(plain(template.replace("~", "")), template)
    return groups, toned


def names(language, order):
    known = {}
    for package, folder in [("annotations", "annotations"), ("annotations-derived", "annotationsDerived")]:
        data = json.loads(load("https://raw.githubusercontent.com/unicode-org/cldr-json/"
                               f"{CLDR}/cldr-json/cldr-{package}-full/{folder}/{language}/annotations.json"))
        known.update(data[folder]["annotations"])
    lines = []
    for e in order:
        entry = known[plain(e)]
        name = entry["tts"][0]
        words = dict.fromkeys(w for k in entry.get("default", []) for w in re.split(r"[\s:,|]+", k) if w)
        have = set(re.split(r"[\s:,|]+", name.lower()))
        lines.append(f"{name}|{' '.join(w for w in words if w.lower() not in have)}")
    return lines


def main():
    groups, toned = emojis()
    order = [e for g in groups.values() for e in g]
    out = [
        f"// Erzeugt von scripts/emojis.py aus Unicode Emoji {VERSION} und CLDR {CLDR}, nicht von Hand ändern.",
        "// © Unicode, Inc., Unicode License v3, https://www.unicode.org/license.txt",
        "",
        "/// Emojis je Gruppe. Nach | folgt die Vorlage mit Hautton, der Ton steht dort als ~.",
        "const emojiGroups = <String, String>{",
    ]
    for name, list_ in groups.items():
        items = [f"{e}|{toned[plain(e)]}" if plain(e) in toned else e for e in list_]
        out.append(f"  '{name}':")
        rows = [" ".join(items[i:i + 16]) for i in range(0, len(items), 16)]
        out += [f"      '{r}{' ' if i < len(rows) - 1 else ''}'{',' if i == len(rows) - 1 else ''}" for i, r in enumerate(rows)]
    out += ["};", "", "/// Je Sprache eine Zeile pro Emoji in derselben Reihenfolge: Name|weitere Suchwörter.", "const emojiNames = <String, String>{"]
    for language in LANGUAGES:
        text = "\n".join(names(language, order))
        assert "'''" not in text
        out.append(f"  '{language}': r'''\n{text}''',")
    out.append("};")
    TARGET.write_text("\n".join(out) + "\n")
    print(f"{len(order)} Emojis, {len(toned)} mit Hautton, {TARGET.stat().st_size // 1024} KB")


main()

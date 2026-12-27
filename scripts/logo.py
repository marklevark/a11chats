#!/usr/bin/env python3
"""Draws the A11Chats logo: a speech bubble with "A11" cut out.

Writes the Android vectors and all PNG icons (needs ImageMagick).
Run from the repository root: python3 scripts/logo.py
"""
import re
import subprocess
from pathlib import Path

GREEN = "#17825B"
RES = Path("app/android/app/src/main/res")
WEB = Path("app/web")


def f(v):
    return ("%.2f" % v).rstrip("0").rstrip(".")


def path(u=1.0, off=0.0):
    """The logo in a 24x24 box, scaled by u and shifted by off."""
    X = lambda v: f(off + v * u)
    R = lambda v: f(v * u)
    p = lambda x, y: f"{X(x)},{X(y)}"
    bubble = (f"M{p(6, 3)}H{X(18)}A{R(4)},{R(4)} 0,0 1,{p(22, 7)}V{X(13)}A{R(4)},{R(4)} 0,0 1,{p(18, 17)}"
              f"H{X(12)}L{p(6.8, 21.2)}A{R(0.5)},{R(0.5)} 0,0 1,{p(6, 20.8)}V{X(17)}"
              f"A{R(4)},{R(4)} 0,0 1,{p(2, 13)}V{X(7)}A{R(4)},{R(4)} 0,0 1,{p(6, 3)}Z")
    top, bot = 6.5, 13.5
    a0, w, s, tw = 4.5, 6.0, 1.6, 1.2  # A: left edge, width, stroke, flat apex
    c = a0 + w / 2
    k = (w / 2 - tw / 2) / (bot - top)
    cb_top, cb_bot = 10.85, 12.15  # crossbar
    in_r = lambda y: a0 + w - s - k * (bot - y)
    in_l = lambda y: a0 + s + k * (bot - y)
    apex = bot - (w - 2 * s) / (2 * k)
    a = (f"M{p(c - tw / 2, top)}H{X(c + tw / 2)}L{p(a0 + w, bot)}H{X(a0 + w - s)}"
         f"L{p(in_r(cb_bot), cb_bot)}H{X(in_l(cb_bot))}L{p(a0 + s, bot)}H{X(a0)}Z"
         f"M{p(c, apex)}L{p(in_r(cb_top), cb_top)}H{X(in_l(cb_top))}Z")
    one = lambda x0: (f"M{p(x0 + 1.7, top)}L{p(x0, 7.9)}V{X(9.4)}L{p(x0 + 1.8, 8.2)}"
                      f"V{X(bot)}H{X(x0 + 3.5)}V{X(top)}Z")
    return bubble + a + one(11.5) + one(16.0)


def png(out, size, scale, rounded=True):
    big = size * 8  # draw large, then scale down for smooth edges
    u = big * scale / 24
    off = (big - 24 * u) / 2
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{big}" height="{big}" viewBox="0 0 {big} {big}">'
           f'<rect width="{big}" height="{big}" rx="{big * 0.235 if rounded else 0}" fill="{GREEN}"/>'
           f'<path fill="#fff" fill-rule="evenodd" d="{path(u, off)}"/></svg>')
    subprocess.run(["magick", "-background", "none", "svg:-", "-resize", f"{size}x{size}",
                    "-strip", f"PNG32:{out}"], input=svg.encode(), check=True)


def vector(file):
    text = file.read_text()
    file.write_text(re.sub(r'android:pathData="[^"]*"', f'android:pathData="{path()}"', text))


vector(RES / "drawable/ic_launcher_foreground.xml")
vector(RES / "drawable/ic_notification.xml")
for name, size in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
    png(RES / f"mipmap-{name}/ic_launcher.png", size, 0.706)
png(WEB / "favicon.png", 48, 0.75)
for size in (192, 512):
    png(WEB / f"icons/Icon-{size}.png", size, 0.72)
    png(WEB / f"icons/Icon-maskable-{size}.png", size, 0.56, rounded=False)

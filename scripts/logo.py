#!/usr/bin/env python3
"""Draws the A11Chats logo: "A11", the A being a speech bubble.

Writes the Android vectors, all PNG icons (needs ImageMagick) and the SVG for the project page.
Run from the repository root: python3 scripts/logo.py
"""
import subprocess
from concurrent.futures import ThreadPoolExecutor
from math import cos, hypot, radians, sin, sqrt
from pathlib import Path

BLUE, CYAN, BACKGROUND = "#0066FF", "#00D2FF", "#FFFFFF"
RES = Path("app/android/app/src/main/res")
WEB = Path("app/web")
IMAGES = Path("docs/images")

# The logo is drawn in its own units: 448 wide, 315 high.
WIDTH = 448
MIDDLE = (224, 150)  # optical middle, a bit above the real one because of the tail


def f(v):
    return ("%.2f" % v).rstrip("0").rstrip(".")


class Pen:
    """Builds path data, scaled by u and with MIDDLE placed at (mid, mid)."""

    def __init__(self, u, mid):
        self.u, self.dx, self.dy = u, mid - MIDDLE[0] * u, mid - MIDDLE[1] * u
        self.d = ""

    def at(self, p):
        return f"{f(self.dx + p[0] * self.u)},{f(self.dy + p[1] * self.u)}"

    def move(self, p):
        self.d += "M" + self.at(p)

    def line(self, p):
        self.d += "L" + self.at(p)

    def arc(self, r, p, sweep=1, large=0):
        self.d += f"A{f(r * self.u)},{f(r * self.u)} 0,{large} {sweep},{self.at(p)}"

    def close(self):
        self.d += "Z"


def tangent(a, b, r):
    """The edge left of the way from a to b, r away from it: start and end."""
    n = hypot(b[0] - a[0], b[1] - a[1])
    nx, ny = (b[1] - a[1]) / n * r, -(b[0] - a[0]) / n * r
    return (a[0] + nx, a[1] + ny), (b[0] + nx, b[1] + ny)


def path(u, mid):
    pen = Pen(u, mid)

    # A: triangle with round corners, cut off beside the first 1
    left, top, right, r = (54, 214), (144.5, 54), (235, 214), 54
    one, half, gap = 313, 29, 49  # first 1: middle, half its width, distance to the cut
    foot = 240  # middle of its lower end
    cut = one - gap
    p, q = tangent(left, top, r)
    pen.move(p)
    pen.line(q)
    p, q = tangent(top, right, r)
    pen.arc(r, p)
    pen.line((cut, p[1] + (cut - p[0]) * (q[1] - p[1]) / (q[0] - p[0])))
    pen.line((cut, foot))
    # where the cut around the 1 meets the round corner: two circles
    dx, dy = one - right[0], foot - right[1]
    n = hypot(dx, dy)
    a = (r * r - gap * gap + n * n) / (2 * n)
    h = sqrt(r * r - a * a)
    pen.arc(gap, (right[0] + (a * dx - h * dy) / n, right[1] + (a * dy + h * dx) / n), sweep=0)
    pen.arc(r, (right[0], right[1] + r))
    # tail
    base, tip, tr = right[1] + r, (76, 306), 9
    n = hypot(41, 32)
    end = (tip[0] + 32 / n * tr, tip[1] + 41 / n * tr)
    pen.line((end[0] + (end[1] - base) * 41 / 32, base))
    pen.line(end)
    pen.arc(tr, (tip[0] - tr, tip[1]))
    pen.line((tip[0] - tr, base))
    pen.line((left[0], base))
    pen.arc(r, tangent(left, top, r)[0])
    pen.close()

    # hole of the A
    corners, r = [(82, 198), (207, 198), (144.5, 88)], 13
    for i in range(3):
        p, q = tangent(corners[i - 1], corners[i], -r)
        pen.arc(r, p, sweep=0) if i else pen.move(p)
        pen.line(q)
    pen.arc(r, tangent(corners[2], corners[0], -r)[0], sweep=0)
    pen.close()

    # 11: a thick line with round ends, from the flag over the top to the foot
    for x in (one, one + 106):
        flag, top, r = (x - 34, 59), (x, 30), half
        p, q = tangent(flag, top, r)
        inner = x - r
        pen.move(p)
        pen.line(q)
        pen.arc(r, (x + r, top[1]))
        pen.line((x + r, foot))
        pen.arc(r, (inner, foot))
        pen.line((inner, flag[1] + sqrt(r * r - (inner - flag[0]) ** 2)))
        pen.arc(r, p)
        pen.close()
    return pen.d


def gradient(u, mid):
    """Start and end of the colour gradient, 24 degrees upwards."""
    d = (cos(radians(24)), -sin(radians(24)))
    return [(mid + d[0] * s * u, mid + d[1] * s * u) for s in (-235, 260)]


def png(out, size, width, rounded=True, background=True):
    """width: the logo's share of the icon's width."""
    big = size * 8  # draw large, then scale down for smooth edges
    shape = lambda draw: ["(", "-size", f"{big}x{big}", "xc:none", "-fill", "white", "-draw", draw,
                          "-resize", f"{size}x{size}", ")"]
    ends = ",".join(f(v) for point in gradient(size * width / WIDTH, size / 2) for v in point)
    # ImageMagick cannot fill an SVG path with a gradient, so the logo is cut out of one
    cmd = ["magick", "-size", f"{size}x{size}", "-define", f"gradient:vector={ends}", f"gradient:{BLUE}-{CYAN}", "-alpha", "set",
           *shape(f"fill-rule evenodd path '{path(big * width / WIDTH, big / 2)}'"), "-compose", "DstIn", "-composite"]
    if background:
        box, r = f"0,0 {big - 1},{big - 1}", f(big * 0.235)
        cmd += [*shape(f"fill {BACKGROUND} " + (f"roundrectangle {box} {r},{r}" if rounded else f"rectangle {box}")),
                "-compose", "DstOver", "-composite"]
    subprocess.run([*cmd, "-strip", f"PNG32:{out}"], check=True)


def vector(out, size, width, coloured):
    u, mid = size * width / WIDTH, size / 2
    (x1, y1), (x2, y2) = gradient(u, mid)
    fill = f"""
        <aapt:attr name="android:fillColor">
            <gradient android:type="linear"
                android:startX="{f(x1)}" android:startY="{f(y1)}" android:endX="{f(x2)}" android:endY="{f(y2)}"
                android:startColor="{BLUE}" android:endColor="{CYAN}"/>
        </aapt:attr>
    </path>""" if coloured else ""
    out.write_text(f"""<vector xmlns:android="http://schemas.android.com/apk/res/android"{'''
    xmlns:aapt="http://schemas.android.com/aapt"''' if coloured else ""}
    android:width="{size}dp" android:height="{size}dp" android:viewportWidth="{size}" android:viewportHeight="{size}">
    <path {"" if coloured else 'android:fillColor="#FFFFFFFF" '}android:fillType="evenOdd"
        android:pathData="{path(u, mid)}"{">" + fill if coloured else "/>"}
</vector>
""")


def svg(out, size):
    """The bare logo, readable on light and dark."""
    u, mid = size / WIDTH, size / 2
    (x1, y1), (x2, y2) = gradient(u, mid)
    out.write_text(f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 {f(size * 0.14)} {size} {f(size * 0.72)}">
<title>A11Chats</title>
<linearGradient id="g" gradientUnits="userSpaceOnUse" x1="{f(x1)}" y1="{f(y1)}" x2="{f(x2)}" y2="{f(y2)}">
<stop stop-color="{BLUE}"/><stop offset="1" stop-color="{CYAN}"/>
</linearGradient>
<path fill="url(#g)" fill-rule="evenodd" d="{path(u, mid)}"/>
</svg>
""")


svg(IMAGES / "logo.svg", 512)
vector(RES / "drawable/ic_launcher_foreground.xml", 108, 0.5, coloured=True)
vector(RES / "drawable/ic_notification.xml", 24, 0.94, coloured=False)
(RES / "values/colors.xml").write_text(f"""<resources>
    <color name="ic_launcher_background">{BACKGROUND}</color>
</resources>
""")
with ThreadPoolExecutor(4) as pool:
    jobs = [pool.submit(png, RES / f"mipmap-{name}/ic_launcher.png", size, 0.75)
            for name, size in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items()]
    jobs.append(pool.submit(png, WEB / "favicon.png", 48, 1, background=False))
    for size in (192, 512):
        jobs.append(pool.submit(png, WEB / f"icons/Icon-{size}.png", size, 0.75))
        jobs.append(pool.submit(png, WEB / f"icons/Icon-maskable-{size}.png", size, 0.62, rounded=False))
for job in jobs:
    job.result()

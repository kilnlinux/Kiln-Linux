#!/usr/bin/env python3
"""Kiln wallpapers. Deterministic (seeded) so the set is reproducible.

Writes <name>.svg next to this file; render with `make` in this directory's
parent tooling (scripts/render-wallpapers.sh). Palette from branding/README:
charcoal #1a1a1a, bone #ededed, kiln brick #a4471f.
"""
import math
import os
import random

W, H = 3840, 2160
OUT = os.path.dirname(os.path.abspath(__file__))

# Fired-clay palette around the brand colours.
CHAR = "#1a1a1a"
BONE = "#ededed"
BRICK = "#a4471f"

GRAIN = """<filter id="grain" x="0" y="0" width="100%" height="100%">
  <feTurbulence type="fractalNoise" baseFrequency="0.85" numOctaves="2" seed="{seed}" stitchTiles="stitch"/>
  <feColorMatrix type="saturate" values="0"/>
</filter>"""


def svg(name, body, defs="", grain=0.07, seed=1):
    g = f'<rect width="{W}" height="{H}" filter="url(#grain)" opacity="{grain}"/>' if grain else ""
    doc = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">'
           f'<defs>{GRAIN.format(seed=seed)}{defs}</defs>{body}{g}</svg>')
    with open(os.path.join(OUT, name + ".svg"), "w") as f:
        f.write(doc)


def mix(a, b, t):
    a = [int(a[i:i + 2], 16) for i in (1, 3, 5)]
    b = [int(b[i:i + 2], 16) for i in (1, 3, 5)]
    return "#" + "".join(f"{round(x + (y - x) * t):02x}" for x, y in zip(a, b))


def wave(rng, y, amp, n=4):
    """A smooth irregular horizontal line: sum of a few random sines."""
    parts = [(rng.uniform(0.5, 3.5) * math.tau / W, rng.uniform(0, math.tau), amp * rng.uniform(0.3, 1)) for _ in range(n)]
    pts = []
    for x in range(0, W + 41, 40):
        pts.append((x, y + sum(a * math.sin(f * x + p) for f, p, a in parts)))
    return pts


def rough(rng, y, tilt, amp):
    """A natural edge: a gentle tilt plus noise at several scales, not a sine wave."""
    oct_ = [(rng.uniform(0, math.tau), 1 / f, a) for f, a in ((900, amp), (260, amp * .35), (70, amp * .12))]
    pts = []
    for x in range(0, W + 25, 24):
        pts.append((x, y + tilt * (x - W / 2) + sum(a * math.sin(x * k + p) for p, k, a in oct_)))
    return pts


def strata():
    """Sediment in a cut bank: mostly dark, uneven warm layers near the bottom."""
    rng = random.Random(7)
    layers = [  # (thickness share, colour)
        (.30, "#1a1a1a"), (.06, "#211e1c"), (.02, "#3a2a22"), (.09, "#1f1b19"),
        (.015, "#7d3a1f"), (.05, "#2b211c"), (.03, "#5a3221"), (.012, "#c98a4b"),
        (.07, "#3d2a21"), (.05, BRICK), (.01, "#d9b383"), (.06, "#6e3a22"),
        (.025, "#2a1f1a"), (.08, "#8f4a26"), (.02, "#b8622f"), (.12, "#4a2e21"),
    ]
    total = sum(t for t, _ in layers)
    body = [f'<rect width="{W}" height="{H}" fill="#1a1a1a"/>']
    y = -60.0
    for t, col in layers:
        line = rough(rng, y, -0.045, 10 + t * 120)
        d = "M" + " L".join(f"{x:.0f},{yy:.1f}" for x, yy in line) + f" L{W},{H + 200} L0,{H + 200} Z"
        body.append(f'<path d="{d}" fill="{col}"/>')
        y += t / total * (H + 260)
    svg("strata", "".join(body), grain=0.09, seed=3)


def rings():
    """Throwing rings: the spiral grooves inside a bowl thrown on the wheel."""
    rng = random.Random(41)
    cx, cy = W * 0.78, H * 0.55
    body = [f'<rect width="{W}" height="{H}" fill="#1c1715"/>']
    r = 60.0
    while r < W * 1.1:
        wob = rng.uniform(4, 14)
        ph = rng.uniform(0, math.tau)
        pts = []
        for k in range(0, 361, 3):
            a = math.radians(k)
            rr = r + wob * math.sin(3 * a + ph) + rng.uniform(-1.5, 1.5)
            pts.append(f"{cx + rr * math.cos(a):.0f},{cy + rr * 0.93 * math.sin(a):.0f}")
        light = rng.random() < 0.5
        col = mix("#3a2a22", "#8a4a2a", min(1, r / (W * 0.9))) if light else "#120e0c"
        body.append(f'<polygon points="{" ".join(pts)}" fill="none" stroke="{col}" stroke-width="{rng.uniform(2, 9):.1f}" opacity="{rng.uniform(.35, .9):.2f}"/>')
        r += rng.uniform(14, 46)
    svg("rings", "".join(body), grain=0.09, seed=19)


def tenmoku():
    """Tenmoku glaze: rust 'hare's fur' streaks breaking at the rim, fading as the glaze pools."""
    rng = random.Random(23)
    fade = (f'<linearGradient id="f" x1="0" y1="0" x2="0" y2="{H}" gradientUnits="userSpaceOnUse">'
            '<stop offset="0" stop-color="#fff"/><stop offset=".35" stop-color="#fff" stop-opacity=".85"/>'
            '<stop offset=".8" stop-color="#fff" stop-opacity="0"/></linearGradient>'
            f'<mask id="fm"><rect width="{W}" height="{H}" fill="url(#f)"/></mask>')
    body = [f'<rect width="{W}" height="{H}" fill="#14100e"/>', '<g mask="url(#fm)">']
    x = 0.0
    while x < W:
        x += rng.expovariate(1 / 2.2)  # clumpy spacing, like real fur
        top = rng.uniform(-40, 60)
        # glaze runs further in some places: a slow swell across the width
        run = 0.8 + 0.2 * math.sin(x / 470 + 0.8) * math.sin(x / 1310 + 2.1)
        length = rng.uniform(H * 0.08, H * 0.75) * run
        sway = rng.uniform(-14, 14)
        col = rng.choice(["#6b2f17", "#8a3e1d", BRICK, "#b5622e", "#5a2814", "#c47a40", "#3a1e12"])
        body.append(f'<path d="M{x:.1f},{top:.0f} q{sway:.0f},{length / 2:.0f} {sway / 3:.0f},{length:.0f}" stroke="{col}" stroke-width="{rng.uniform(.8, 3.2):.1f}" stroke-linecap="round" fill="none" opacity="{rng.uniform(.2, .75):.2f}"/>')
    body.append('</g>')
    svg("tenmoku", "".join(body), defs=fade, grain=0.08, seed=9)


def ash():
    """Wood-fired ash glaze on pale clay: speckle, denser where ash fell heavier."""
    rng = random.Random(31)
    body = [f'<rect width="{W}" height="{H}" fill="#e9e2d6"/>']
    for _ in range(11000):
        # bias toward the upper left, where the flame side of the pot would be
        x, y = W * rng.random() ** 1.3, H * rng.random() ** 1.15
        r = rng.choice([0.9, 1.2, 1.6, 2.2]) if rng.random() < 0.97 else rng.uniform(3, 7)
        col = rng.choice(["#8c7f6c", "#6e5f4d", "#a89a85", "#4a3a2c", "#7a4a2a"])
        body.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{r:.1f}" fill="{col}" opacity="{rng.uniform(.35, .9):.2f}"/>')
    svg("ash", "".join(body), grain=0.06, seed=13)


MARK = '''<mask id="m"><rect width="128" height="128" fill="#fff"/>
  <g transform="rotate(-14 64 64)" fill="#000"><rect x="-20" y="54" width="170" height="9"/><rect x="-20" y="80" width="170" height="9"/></g>
</mask>'''


def mark(name, bg, fg, grain):
    """The striped triangle, large and cropped by the bottom-right edge."""
    body = (f'<rect width="{W}" height="{H}" fill="{bg}"/>'
            f'<g transform="translate(2050 520) scale(17)"><path d="M64 8 L120 116 H8 Z" fill="{fg}" mask="url(#m)"/></g>')
    svg(name, body, defs=MARK, grain=grain, seed=17)


def ridge(rng, base, amp, octaves=7, mesa=None, step=8):
    """A skyline from fractal noise (octaves halve in size and strength), so it never
    repeats. mesa=(height) flattens anything above it into a table top, Mars-style."""
    oc = [(rng.uniform(0, math.tau), 1.3 * 2 ** k * math.tau / W, amp * 0.55 ** k) for k in range(octaves)]
    pts = []
    for x in range(-step, W + 2 * step, step):
        h = sum(a * math.sin(f * x + p) for p, f, a in oc)
        if mesa is not None and h > mesa:
            h = mesa + (h - mesa) * 0.08
        pts.append(f"{x},{base - h:.1f}")
    return "M" + " L".join(pts) + f" L{W + 2 * step},{H + 10} L{-step},{H + 10} Z"


def mars():
    """Sunset on Mars: dust scatters red, so the sky is butterscotch and the
    sun itself sits in a cold blue halo. Phobos overhead, mesas fading in the dust."""
    rng = random.Random(1976)
    sx, sy = W * 0.66, H * 0.5  # sun, just above the far ridge
    defs = f'''
<linearGradient id="sky" x1="0" y1="0" x2="0" y2="{H}" gradientUnits="userSpaceOnUse">
  <stop offset="0" stop-color="#1e1416"/><stop offset=".22" stop-color="#4e2c26"/>
  <stop offset=".40" stop-color="#a05a38"/><stop offset=".52" stop-color="#dca170"/>
</linearGradient>
<radialGradient id="halo" cx="{sx}" cy="{sy}" r="{H * 0.36:.0f}" gradientUnits="userSpaceOnUse">
  <stop offset="0" stop-color="#f4f8fa"/><stop offset=".04" stop-color="#cfe0ea"/>
  <stop offset=".16" stop-color="#8fb0c4" stop-opacity=".8"/><stop offset=".45" stop-color="#8a9aa3" stop-opacity=".22"/>
  <stop offset="1" stop-color="#8a9aa3" stop-opacity="0"/>
</radialGradient>
<linearGradient id="haze" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="#d9a073" stop-opacity="0"/><stop offset=".55" stop-color="#d9a073" stop-opacity=".6"/>
  <stop offset="1" stop-color="#d9a073" stop-opacity="0"/>
</linearGradient>
<linearGradient id="rim" x1="0" y1="0" x2="1" y2="0">
  <stop offset="0" stop-color="#e8a978" stop-opacity="0"/><stop offset=".66" stop-color="#f0b886" stop-opacity=".35"/>
  <stop offset="1" stop-color="#e8a978" stop-opacity="0"/>
</linearGradient>
<radialGradient id="dark" cx=".5" cy=".42" r=".78">
  <stop offset=".55" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".5"/>
</radialGradient>'''
    b = [f'<rect width="{W}" height="{H}" fill="url(#sky)"/>']
    for _ in range(220):
        x, y = rng.uniform(0, W), H * 0.28 * rng.random() ** 1.6
        b.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{rng.uniform(1, 2.8):.1f}" fill="#f3e6d8" opacity="{rng.uniform(.2, .8) * (1 - y / (H * .28)):.2f}"/>')
    b.append(f'<rect width="{W}" height="{H}" fill="url(#halo)"/>')
    b.append(f'<circle cx="{sx}" cy="{sy}" r="26" fill="#fdfefe"/>')
    # Phobos: small and lumpy, lit from the sun side
    px, py = W * 0.18, H * 0.16
    b.append(f'<g transform="rotate(-25 {px} {py})"><ellipse cx="{px}" cy="{py}" rx="30" ry="23" fill="#2e211d"/>'
             f'<ellipse cx="{px + 8}" cy="{py - 1}" rx="22" ry="19" fill="#9a8476" opacity=".85"/>'
             f'<circle cx="{px + 2}" cy="{py + 4}" r="5" fill="#5a4a42" opacity=".7"/></g>')
    layers = [  # base y, amplitude, mesa cap, colour; far to near
        (H * 0.585, 70, 40, "#c48660"),
        (H * 0.62, 110, 70, "#a86844"),
        (H * 0.68, 140, 95, "#874c31"),
        (H * 0.77, 90, None, "#663624"),
    ]
    for i, (base, amp, cap, col) in enumerate(layers):
        b.append(f'<path d="{ridge(rng, base, amp, mesa=cap)}" fill="{col}"/>')
        b.append(f'<rect y="{base - amp * .2:.0f}" width="{W}" height="{H * 0.12:.0f}" fill="url(#haze)" opacity="{.95 - i * .28:.2f}"/>')
    # near dune, with sunlight catching its crest
    d = ridge(rng, H * 0.87, 70, octaves=4)
    b.append(f'<path d="{d}" fill="#4a2619"/>')
    b.append(f'<path d="{d}" fill="none" stroke="url(#rim)" stroke-width="3"/>')
    fy = H * 0.86
    for k in range(18):  # wind ripples
        y = fy + 60 + (H - fy - 50) * (k / 18) ** 0.85
        pts = " ".join(f"{x},{y + 6 * math.sin(x / (90 + k * 8) + k) + rng.uniform(-2, 2):.0f}" for x in range(0, W + 40, 40))
        b.append(f'<polyline points="{pts}" fill="none" stroke="#33190f" stroke-width="{1.5 + k * .15:.1f}" opacity="{.25 + k * .02:.2f}"/>')
    for _ in range(90):  # rocks: shadow pointing away from the sun, sunlit top edge
        x = rng.uniform(0, W)
        t = rng.random() ** 2.2
        y = fy + 70 + (H - fy - 60) * t
        r = (4 + 44 * t) * rng.uniform(.5, 1.3)
        lean = -1 if x > sx else 1
        b.append(f'<ellipse cx="{x + lean * r * 1.7:.0f}" cy="{y + r * .2:.0f}" rx="{r * 2:.1f}" ry="{r * .3:.1f}" fill="#160a07" opacity=".6"/>')
        rock = f"M{x - r:.0f},{y:.0f} Q{x - r * .7:.0f},{y - r * .95:.0f} {x:.0f},{y - r * .85:.0f} T{x + r:.0f},{y:.0f} Z"
        b.append(f'<path d="{rock}" fill="{rng.choice(["#2e1710", "#3a1d14", "#26130d"])}"/>')
        b.append(f'<path d="M{x - r * .55:.0f},{y - r * .72:.0f} Q{x:.0f},{y - r * .98:.0f} {x + r * .5:.0f},{y - r * .7:.0f}" fill="none" stroke="#a8673f" stroke-width="{max(1.5, r * .09):.1f}" opacity=".6"/>')
    b.append(f'<rect width="{W}" height="{H}" fill="url(#dark)"/>')
    svg("mars", "".join(b), defs=defs, grain=0.07, seed=21)

if __name__ == "__main__":
    strata()
    rings()
    tenmoku()
    ash()
    mark("mark-dark", CHAR, BRICK, 0.08)
    mark("mark-light", BONE, "#1a1a1a", 0.05)
    mars()

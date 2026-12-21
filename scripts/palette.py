#!/usr/bin/env python3
"""Material 3 tonal palettes from the Kiln logo orange.

The Qt style and Plasma Style generators (scripts/kvantum.py, scripts/plasma-style.py)
import scheme() at build time, so a new seed restyles them. Everything else has the
output committed as values (branding/plasma/Mars.colors, branding/branding.env, the
SDDM theme, Kiln Welcome, Kiln Hub's Tokens.qml): rerun after changing the seed and
copy the new values over.

Tone = CIELAB L* (as in Material 3's HCT). Hue and chroma are CIELAB LCh, a close
stand-in for HCT's CAM16 that needs no library; chroma is reduced until the colour
fits in sRGB. Usage: scripts/palette.py [seed-hex]; generators import scheme().
"""
import math
import sys

def srgb_to_lab(hex_):
    rgb = [int(hex_.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb]
    x = (0.4124 * lin[0] + 0.3576 * lin[1] + 0.1805 * lin[2]) / 0.95047
    y = 0.2126 * lin[0] + 0.7152 * lin[1] + 0.0722 * lin[2]
    z = (0.0193 * lin[0] + 0.1192 * lin[1] + 0.9505 * lin[2]) / 1.08883
    f = [t ** (1 / 3) if t > 216 / 24389 else (24389 / 27 * t + 16) / 116 for t in (x, y, z)]
    return 116 * f[1] - 16, 500 * (f[0] - f[1]), 200 * (f[1] - f[2])

def lch_to_srgb(l, c, h):
    a, b = c * math.cos(math.radians(h)), c * math.sin(math.radians(h))
    fy = (l + 16) / 116
    fx, fz = fy + a / 500, fy - b / 200
    inv = lambda t: t ** 3 if t ** 3 > 216 / 24389 else (116 * t - 16) / (24389 / 27)
    x, y, z = inv(fx) * 0.95047, inv(fy), inv(fz) * 1.08883
    lin = (3.2406 * x - 1.5372 * y - 0.4986 * z,
           -0.9689 * x + 1.8758 * y + 0.0415 * z,
           0.0557 * x - 0.2040 * y + 1.0570 * z)
    if any(v < -1e-4 or v > 1 + 1e-4 for v in lin):
        return None
    gam = [12.92 * v if v <= 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055 for v in lin]
    return tuple(round(min(1, max(0, v)) * 255) for v in gam)

def tone(t, c, h):
    while c > 0:
        rgb = lch_to_srgb(t, c, h)
        if rgb:
            return rgb
        c -= 0.5
    return lch_to_srgb(t, 0, h)

SEED = "#f94c01"   # the Kiln logo's orange (branding/logo)
TONES = (0, 4, 6, 10, 12, 17, 20, 22, 24, 30, 40, 50, 60, 70, 80, 87, 90, 92, 95, 98, 100)


def palettes(seed=SEED):
    """Material 3 "tonal spot" palettes: name -> (chroma, hue)."""
    l, a, b = srgb_to_lab(seed)
    hue, chroma = math.degrees(math.atan2(b, a)) % 360, math.hypot(a, b)
    return {  # a strong primary, quiet secondary and neutrals
        "primary": (max(chroma, 48), hue),
        "secondary": (16, hue),
        "tertiary": (24, (hue + 60) % 360),
        "neutral": (6, hue),
        "neutral-variant": (10, hue),
        "error": (60, 30),
    }


def scheme(seed=SEED):
    """Tone lookup for generators: scheme()["primary"](80) -> (r, g, b)."""
    return {name: (lambda t, c=c, h=h: tone(t, c, h)) for name, (c, h) in palettes(seed).items()}


if __name__ == "__main__":
    seed = sys.argv[1] if len(sys.argv) > 1 else SEED
    l, a, b = srgb_to_lab(seed)
    hue, chroma = math.degrees(math.atan2(b, a)) % 360, math.hypot(a, b)
    print(f"seed {seed}: L* {l:.1f}, chroma {chroma:.1f}, hue {hue:.1f}")
    for name, (c, h) in palettes(seed).items():
        print(f"\n{name}")
        for t in TONES:
            r, g, bl = tone(t, c, h)
            print(f"  T{t:<3} #{r:02x}{g:02x}{bl:02x}  {r},{g},{bl}")

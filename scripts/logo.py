#!/usr/bin/env python3
"""Kiln logo from geometry: writes branding/logo/*.svg and logo.txt.

The owner's logo (branding/logo/source.png, 1254 px) redrawn from circles
fitted to its edges, so no tracing noise: an orange planet cut by a curved
gap from a red crescent, and a small red moon. Shapes are plain arc paths
(no masks or clip paths, which QtSvg and some icon renderers drop).

  scripts/logo.py            # rewrite branding/logo/
"""
import math
import os

# Fitted in source.png pixels: (cx, cy, r).
PLANET = (574.0, 649.0, 424.0)
CUT_ORANGE = (284.0, 344.0, 585.0)   # the orange body is the planet inside this circle
CUT_RED = (371.0, 433.0, 546.0)      # the crescent is the planet outside this one
MOON = (1006.0, 296.0, 79.0)
ORANGE, RED, MOON_RED = "#F94C01", "#BE0112", "#CF0714"

# Small sizes (16-24 px): the gap and the moon would blur away, so the small
# drawing opens the gap and grows the moon (CUT_RED grows, the moon by 40%).
SMALL_GAP = 60.0
SMALL_MOON = 1.4

# Content box in source pixels, centred in a square viewBox of 64 units.
X0, X1, Y0, Y1 = 150.0, 1085.0, 217.0, 1073.0
S = 60.0 / (X1 - X0)
OX = (X0 + X1) / 2 - 32 / S
OY = (Y0 + Y1) / 2 - 32 / S


def t(x, y):
    return (x - OX) * S, (y - OY) * S


def meet(a, b):
    """Intersection points of circles a and b."""
    (x0, y0, r0), (x1, y1, r1) = a, b
    dx, dy = x1 - x0, y1 - y0
    d = math.hypot(dx, dy)
    l = (r0 * r0 - r1 * r1 + d * d) / (2 * d)
    h = math.sqrt(r0 * r0 - l * l)
    mx, my = x0 + l * dx / d, y0 + l * dy / d
    return (mx + h * dy / d, my - h * dx / d), (mx - h * dy / d, my + h * dx / d)


def f(v):
    return ("%.2f" % v).rstrip("0").rstrip(".")


def pt(p):
    x, y = t(*p)
    return f(x) + " " + f(y)


def arc(r, large, sweep, p):
    return "A%s %s 0 %d %d %s" % (f(r * S), f(r * S), large, sweep, pt(p))


def lens(planet, cut, inside):
    """Planet inside (orange body) or outside (crescent) the cut circle."""
    p, q = meet(planet, cut)
    if inside:
        # along the planet's rim the short way round, back along the cut circle
        return "M%s%s%sZ" % (pt(p), arc(planet[2], 1, 1, q), arc(cut[2], 0, 1, p))
    return "M%s%s%sZ" % (pt(p), arc(planet[2], 0, 0, q), arc(cut[2], 0, 1, p))


def circle(c, scale=1.0):
    x, y = t(c[0], c[1])
    return 'cx="%s" cy="%s" r="%s"' % (f(x), f(y), f(c[2] * scale * S))


def shapes(small=False):
    cut_red = CUT_RED if not small else (CUT_RED[0], CUT_RED[1], CUT_RED[2] + SMALL_GAP)
    return (lens(PLANET, CUT_ORANGE, True), lens(PLANET, cut_red, False),
            circle(MOON, SMALL_MOON if small else 1.0))


def svg(colours, small=False, title="Kiln"):
    body, crescent, moon = shapes(small)
    a, b, c = colours
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">'
            '<title>%s</title><path fill="%s" d="%s"/><path fill="%s" d="%s"/>'
            '<circle fill="%s" %s/></svg>\n' % (title, a, body, b, crescent, c, moon))


def ascii_art(rows=20, cols=44):
    """The logo for fastfetch: $1 orange planet, $2 red crescent and moon."""
    def inside(c, x, y, grow=0.0):
        return math.hypot(x - c[0], y - c[1]) <= c[2] + grow

    def what(x, y):
        if inside(MOON, x, y):
            return 2
        if not inside(PLANET, x, y):
            return 0
        if inside(CUT_ORANGE, x, y):
            return 1
        return 0 if inside(CUT_RED, x, y, SMALL_GAP) else 2

    out = []
    for r in range(rows):
        line, cur = "", 0
        for c in range(cols):
            # 3x3 supersample; a cell is filled when most samples hit
            hits = [what(X0 + (c + (i + .5) / 3) * (X1 - X0) / cols,
                         Y0 + (r + (j + .5) / 3) * (Y1 - Y0) / rows)
                    for i in range(3) for j in range(3)]
            k = max((1, 2), key=hits.count) if hits.count(0) < 5 else 0
            if k and k != cur:
                line += "$%d" % k
                cur = k
            line += "#" if k else " "
        out.append(line.rstrip())
    return "\n".join(out) + "\n"


def main():
    d = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "branding", "logo")
    colour = (ORANGE, RED, MOON_RED)
    files = {
        "kiln.svg": svg(colour),
        "kiln-small.svg": svg(colour, small=True),
        "mark.svg": svg(colour),
        "mark-light.svg": svg(("#FFF4EE",) * 3),
        "mark-dark.svg": svg(("#1C110B",) * 3),
        "logo.txt": ascii_art(),
    }
    for name, text in files.items():
        with open(os.path.join(d, name), "w") as fh:
            fh.write(text)


if __name__ == "__main__":
    main()

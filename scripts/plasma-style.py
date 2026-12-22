#!/usr/bin/env python3
"""Plasma Style "Kiln M3": panels, popups, tooltips and list highlights.

Colours come from scripts/palette.py (Material 3 dark roles), so a new seed
restyles it. scripts/install-theme.sh runs this at build time:

  scripts/plasma-style.py <dir>     # writes a desktoptheme into <dir>

Only the backgrounds and view items are drawn here; every other element
(buttons, sliders, switches, icons) falls back to Breeze, which takes its
colours from the Kiln Mars scheme. Frames follow Plasma's FrameSvg naming
(topleft, top, ..., center, with "mask-" and "shadow-" prefixes and
"hint-*-margin" sizes). Original artwork: rectangles, arcs and gradients.
"""
import json
import os
import sys

sys.dont_write_bytecode = True   # no __pycache__ in the repo at build time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import palette  # noqa: E402

ID, NAME = "kiln-m3", "Kiln M3"
P = palette.scheme()
n, s = P["neutral"], P["secondary"]


def hx(rgb):
    return "#%02x%02x%02x" % rgb


def mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


SURFACE = n(12)                    # Material surface container
SURFACE_HIGH = n(17)
ON_SURFACE = n(95)
TONAL = s(30)                      # secondary container: selection
ON_TONAL = s(90)
EDGE = (hx(ON_SURFACE), 0.12)      # the glass hairline (spec: border rgba(255,220,200,0.14))
SHADOW = 22                        # shadow depth outside popups and panels, px


def paint(fill):
    if fill is None:
        return 'fill="#000000" fill-opacity="0"'
    if isinstance(fill, tuple):
        return 'fill="%s" fill-opacity="%.3f"' % fill
    return 'fill="%s"' % fill


class Svg:
    def __init__(self):
        self.parts, self.y = [], 0

    def frame(self, prefix, r, fill, edge=None, centre=8):
        """Nine pieces of a rounded rectangle with corner radius r, one row of the sheet."""
        x0, y0, w = 0, self.y, centre
        self.y += 2 * r + w + 16
        pre = prefix + "-" if prefix else ""
        X, Y = x0 + r, y0 + r

        def add(id_, body, box):
            bx, by, bw, bh = box
            self.parts.append('<g id="%s%s"><rect x="%s" y="%s" width="%s" height="%s" fill="none"/>%s</g>'
                              % (pre, id_, bx, by, bw, bh, body))

        def corner(cx, cy, sx, sy):
            sweep = 0 if sx * sy < 0 else 1
            ox, oy = cx + sx * r, cy + sy * r
            body = '<path d="M%s %s L%s %s A%s %s 0 0 %d %s %s Z" %s/>' % (
                cx, cy, ox, cy, r, r, sweep, cx, oy, paint(fill))
            if edge:
                i = r - 1
                body += ('<path d="M%s %s A%s %s 0 0 %d %s %s L%s %s A%s %s 0 0 %d %s %s Z" %s/>' % (
                    ox, cy, r, r, sweep, cx, oy, cx, cy + sy * i, i, i, 1 - sweep, cx + sx * i, cy, paint(edge)))
            return body, (min(cx, ox), min(cy, oy), r, r)

        def side(bx, by, bw, bh, ex, ey, ew, eh):
            body = '<rect x="%s" y="%s" width="%s" height="%s" %s/>' % (bx, by, bw, bh, paint(fill))
            if edge:
                body += '<rect x="%s" y="%s" width="%s" height="%s" %s/>' % (ex, ey, ew, eh, paint(edge))
            return body, (bx, by, bw, bh)

        add("topleft", *corner(X, Y, -1, -1))
        add("topright", *corner(X + w, Y, 1, -1))
        add("bottomleft", *corner(X, Y + w, -1, 1))
        add("bottomright", *corner(X + w, Y + w, 1, 1))
        add("top", *side(X, y0, w, r, X, y0, w, 1))
        add("bottom", *side(X, Y + w, w, r, X, Y + w + r - 1, w, 1))
        add("left", *side(x0, Y, r, w, x0, Y, 1, w))
        add("right", *side(X + w, Y, r, w, X + w + r - 1, Y, 1, w))
        add("center", '<rect x="%s" y="%s" width="%s" height="%s" %s/>' % (X, Y, w, w, paint(fill)), (X, Y, w, w))

    def shadow(self, size, alpha, r):
        """Soft shadow pieces (KWin draws them around the window). Each piece reaches r px under
        the window ("shadow-hint-*-inset" = r) so the rounded corners are shaded too, and is
        transparent where the glass is, so it never darkens the surface itself."""
        y0 = self.y
        T, w = size + r, 8                 # piece depth: r under the window, size outside
        self.y += 2 * T + w + 16
        X, Y = T, y0 + T                   # inner corners of the sheet
        k = r / T                          # where the window's edge falls along each gradient
        defs = []

        def grad(id_, kind, attrs):
            stops = ('<stop offset="0" stop-color="#000" stop-opacity="0"/>'
                     '<stop offset="%.4f" stop-color="#000" stop-opacity="0"/>'
                     '<stop offset="%.4f" stop-color="#000" stop-opacity="%.3f"/>'
                     '<stop offset="%.4f" stop-color="#000" stop-opacity="%.3f"/>'
                     '<stop offset="1" stop-color="#000" stop-opacity="0"/>'
                     % (max(k - 0.002, 0), k, alpha, k + 0.45 * (1 - k), alpha * 0.35))
            defs.append('<%s id="%s" gradientUnits="userSpaceOnUse" %s>%s</%s>' % (kind, id_, attrs, stops, kind))

        def piece(id_, box, fill):
            bx, by, bw, bh = box
            self.parts.append('<rect id="shadow-%s" x="%s" y="%s" width="%s" height="%s" fill="%s"/>'
                              % (id_, bx, by, bw, bh, fill))

        # Corners: centred on the corner arc's centre, r inside the window's square corner.
        for nm, (cx, cy, bx, by) in {
                "topleft": (X, Y, 0, y0), "topright": (X + w, Y, X + w, y0),
                "bottomleft": (X, Y + w, 0, Y + w), "bottomright": (X + w, Y + w, X + w, Y + w)}.items():
            gid = "sh-%s-%d" % (nm, y0)
            grad(gid, "radialGradient", 'cx="%s" cy="%s" r="%s"' % (cx, cy, T))
            piece(nm, (bx, by, T, T), "url(#%s)" % gid)
        for nm, (x1, y1, x2, y2, box) in {
                "top": (0, Y, 0, y0, (X, y0, w, T)), "bottom": (0, Y + w, 0, Y + w + T, (X, Y + w, w, T)),
                "left": (X, 0, 0, 0, (0, Y, T, w)), "right": (X + w, 0, X + w + T, 0, (X + w, Y, T, w))}.items():
            gid = "sh-%s-%d" % (nm, y0)
            grad(gid, "linearGradient", 'x1="%s" y1="%s" x2="%s" y2="%s"' % (x1, y1, x2, y2))
            piece(nm, box, "url(#%s)" % gid)
        piece("center", (X, Y, w, w), "none")
        self.parts.insert(0, "<defs>%s</defs>" % "".join(defs))

    def hints(self, margin, prefix="", inset=None):
        """"hint-*-margin" sizes; with inset, also "hint-*-inset" ones (0 is written as 1e-8 so
        the element exists, as Breeze does)."""
        pre = prefix + "-" if prefix else ""
        y = self.y
        self.y += 40
        for side, (w, h) in {"top": (8, margin), "bottom": (8, margin), "left": (margin, 8), "right": (margin, 8)}.items():
            x = {"top": 0, "bottom": 12, "left": 24, "right": 36}[side]
            self.parts.append('<rect id="%shint-%s-margin" x="%d" y="%d" width="%d" height="%d" fill="none"/>'
                              % (pre, side, x, y, w, h))
            if inset is not None:
                d = inset or 1e-8
                iw, ih = (8, d) if side in ("top", "bottom") else (d, 8)
                self.parts.append('<rect id="%shint-%s-inset" x="%d" y="%d" width="%g" height="%g" fill="none"/>'
                                  % (pre, side, x + 48, y, iw, ih))

    def text(self):
        return ('<svg xmlns="http://www.w3.org/2000/svg" width="400" height="%d">\n'
                '<!-- Generated by scripts/plasma-style.py from scripts/palette.py; do not edit. -->\n%s\n</svg>\n'
                % (self.y + 8, "\n".join(self.parts)))


def background(r, fill, margin, shadow=True, edge=EDGE):
    svg = Svg()
    svg.frame("", r, fill, edge)
    svg.frame("mask", r, "#000000")          # blur and contrast region: the rounded shape
    if shadow:
        # Without the shadow hints Plasma guesses how far the shadow sits under the window,
        # which showed through the glass as darker edge strips.
        svg.shadow(SHADOW, 0.34, r)
        svg.hints(SHADOW, "shadow", inset=r)
    svg.hints(margin, inset=0)
    return svg.text()


def viewitem(r=12):
    svg = Svg()
    svg.frame("normal", r, None)
    svg.frame("hover", r, (hx(ON_SURFACE), 0.08))
    svg.frame("selected", r, hx(TONAL))
    svg.frame("selected+hover", r, hx(mix(TONAL, ON_TONAL, 0.08)))
    for p in ("normal", "hover", "selected", "selected+hover"):
        svg.hints(6, p)
    svg.hints(6)
    return svg.text()


def main():
    if len(sys.argv) != 2:
        sys.exit("usage: plasma-style.py <output dir>")
    d = sys.argv[1]
    files = {
        # Panels: glass over KWin's blur; "translucent" is the panel's translucent mode.
        "widgets/panel-background.svg": background(14, (hx(SURFACE), 0.80), 4),
        "translucent/widgets/panel-background.svg": background(14, (hx(SURFACE), 0.55), 4),
        "opaque/widgets/panel-background.svg": background(14, hx(SURFACE), 4, shadow=False),
        "solid/widgets/panel-background.svg": background(14, hx(SURFACE), 4),
        # Popups (Kickoff, the system tray, notifications), dialogs, OSDs.
        "dialogs/background.svg": background(22, (hx(SURFACE), 0.82), 12),
        "translucent/dialogs/background.svg": background(22, (hx(SURFACE), 0.66), 12),
        "opaque/dialogs/background.svg": background(22, hx(SURFACE), 12, shadow=False),
        "solid/dialogs/background.svg": background(22, hx(SURFACE), 12),
        "widgets/tooltip.svg": background(12, (hx(SURFACE_HIGH), 0.92), 8),
        "translucent/widgets/tooltip.svg": background(12, (hx(SURFACE_HIGH), 0.80), 8),
        "opaque/widgets/tooltip.svg": background(12, hx(SURFACE_HIGH), 8, shadow=False),
        "solid/widgets/tooltip.svg": background(12, hx(SURFACE_HIGH), 8),
        # Widgets on the desktop.
        "widgets/background.svg": background(24, (hx(SURFACE), 0.72), 14),
        "translucent/widgets/background.svg": background(24, (hx(SURFACE), 0.56), 14),
        "solid/widgets/background.svg": background(24, hx(SURFACE), 14),
        # List highlights: hover layer, tonal selection.
        "widgets/viewitem.svg": viewitem(),
    }
    for rel, text in files.items():
        path = os.path.join(d, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as fh:
            fh.write(text)
    meta = {"KPlugin": {"Id": ID, "Name": NAME, "Description": "Material 3 glass in the Kiln palette",
                        "License": "MIT", "Authors": [{"Name": "Kiln Linux"}], "Version": "1.0",
                        "EnabledByDefault": True},
            "X-Plasma-API": "5.0"}
    with open(os.path.join(d, "metadata.json"), "w") as fh:
        json.dump(meta, fh, indent=2)
        fh.write("\n")
    with open(os.path.join(d, "plasmarc"), "w") as fh:
        fh.write("# Generated by scripts/plasma-style.py.\n"
                 "[BlurBehindEffect]\nenabled=true\n\n"
                 "[ContrastEffect]\nenabled=true\ncontrast=0.9\nintensity=1.0\nsaturation=1.4\n\n"
                 "[AdaptiveTransparency]\nenabled=true\n")


if __name__ == "__main__":
    main()

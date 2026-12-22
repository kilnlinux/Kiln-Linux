#!/usr/bin/env python3
"""Window decoration "Kiln M3": an Aurorae theme (KWin's SVG decoration engine).

Colours come from scripts/palette.py (Material 3 dark roles), so a new seed
restyles it. scripts/install-theme.sh runs this at build time:

  scripts/aurorae.py <dir>     # writes the theme into <dir> (aurorae/themes/KilnM3)

The title bar is the window surface as glass (KWin blurs behind the "mask"
frame), with rounded top corners and the shadow drawn into the padding, which
Aurorae hands to KWin as the window shadow. Buttons are Material 3 icon
buttons: 22 px tonal circles in 30 px hit targets; close turns to the error
tone on hover, toggled buttons (keep above, all desktops) to primary.
Original artwork: circles, rectangles, strokes and gradients.
"""
import json
import os
import sys

sys.dont_write_bytecode = True   # no __pycache__ in the repo at build time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import palette  # noqa: E402

ID, NAME = "KilnM3", "Kiln M3"
P = palette.scheme()
n, nv, p, s, e = P["neutral"], P["neutral-variant"], P["primary"], P["secondary"], P["error"]

TITLE = n(10)            # the Mars scheme's window colour: the title bar blends into toolbars
TITLE_ALPHA = 1.0        # opaque: translucency showed what is behind unblurred, as seams
ON_SURFACE, ON_VARIANT = n(95), nv(80)

# Geometry, px at scale 1. The shadow is the window shape moved down OFF and
# blurred over S; the padding is how far it reaches past each edge.
R = 12                   # top corner radius
S, OFF = 32, 10
PAD_T, PAD_B, PAD_X = S - OFF, S + OFF, S
TITLE_EDGE, TITLE_H = 4, 30
BUTTON, CIRCLE = 30, 11  # hit target and drawn circle radius


def hx(rgb):
    return "#%02x%02x%02x" % rgb


def mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def paint(fill):
    if fill is None:
        return 'fill="none"'
    if isinstance(fill, tuple) and isinstance(fill[0], str):
        return 'fill="%s" fill-opacity="%.3f"' % fill
    return 'fill="%s"' % fill


# ------------------------------------------------------------------ decoration
class Frame:
    """Nine pieces of a sample window, sliced so that no stretched piece holds a
    corner gradient: margins left/right = PAD_X + R, top = PAD_T + OFF + R (the
    shadow's corner centre), bottom = PAD_B (the window's bottom edge)."""
    ML = PAD_X + R
    MT = PAD_T + OFF + R
    MB = PAD_B
    C = 8                                  # centre piece size

    def __init__(self):
        self.parts, self.defs, self.y = [], [], 0

    def add(self, prefix, fill, shadow_alpha, rounded=True):
        ML, MT, MB, C = self.ML, self.MT, self.MB, self.C
        W, H = 2 * ML + C, MT + C + MB
        x0, y0 = 0, self.y
        self.y += H + 20
        wl, wr, wt, wb = x0 + PAD_X, x0 + W - PAD_X, y0 + PAD_T, y0 + H - PAD_B   # window rect
        st = y0 + PAD_T + OFF                                                    # shadow shape top
        sb = wb + OFF                                                            # shadow shape bottom
        r = R if rounded else 0
        pre = prefix + "-"
        boxes = {
            "topleft": (x0, y0, ML, MT), "top": (x0 + ML, y0, C, MT), "topright": (x0 + ML + C, y0, ML, MT),
            "left": (x0, y0 + MT, ML, C), "center": (x0 + ML, y0 + MT, C, C), "right": (x0 + ML + C, y0 + MT, ML, C),
            "bottomleft": (x0, y0 + MT + C, ML, MB), "bottom": (x0 + ML, y0 + MT + C, C, MB),
            "bottomright": (x0 + ML + C, y0 + MT + C, ML, MB),
        }
        body = {k: [] for k in boxes}

        def rect(piece, x, y, w, h, f):
            if w > 0 and h > 0:
                body[piece].append('<rect x="%s" y="%s" width="%s" height="%s" %s/>' % (x, y, w, h, f))

        # Shadow: gradients in user space, each piece filled where it lies outside the shape.
        if shadow_alpha:
            a = shadow_alpha
            uid = "%s%d" % (prefix.replace("-", ""), y0)

            def stops(k=0.0):
                return ('<stop offset="0" stop-color="#000" stop-opacity="%.3f"/>'
                        '<stop offset="%.4f" stop-color="#000" stop-opacity="%.3f"/>'
                        '<stop offset="%.4f" stop-color="#000" stop-opacity="%.3f"/>'
                        '<stop offset="1" stop-color="#000" stop-opacity="0"/>'
                        % (a, k, a, k + 0.4 * (1 - k), a * 0.4))

            def lin(name, x1, y1, x2, y2):
                gid = "g%s%s" % (uid, name)
                self.defs.append('<linearGradient id="%s" gradientUnits="userSpaceOnUse" x1="%s" y1="%s" x2="%s" y2="%s">%s</linearGradient>'
                                 % (gid, x1, y1, x2, y2, stops()))
                return 'fill="url(#%s)"' % gid

            def rad(name, cx, cy, r0):
                gid = "g%s%s" % (uid, name)
                self.defs.append('<radialGradient id="%s" gradientUnits="userSpaceOnUse" cx="%s" cy="%s" r="%s">%s</radialGradient>'
                                 % (gid, cx, cy, r0 + S, stops(r0 / (r0 + S))))
                return 'fill="url(#%s)"' % gid

            top, bot = lin("t", 0, st, 0, st - S), lin("b", 0, sb, 0, sb + S)
            left, right = lin("l", wl, 0, wl - S, 0), lin("r", wr, 0, wr + S, 0)
            # top corners: radial about the shadow shape's arc centre (= piece's inner corner)
            rect("topleft", x0, y0, ML, MT, rad("tl", x0 + ML, y0 + MT, r))
            rect("topright", x0 + ML + C, y0, ML, MT, rad("tr", x0 + ML + C, y0 + MT, r))
            rect("top", x0 + ML, y0, C, st - y0, top)
            rect("left", x0, y0 + MT, wl - x0, C, left)
            rect("right", wr, y0 + MT, x0 + W - wr, C, right)
            # bottom row: sides down to the shape's bottom, square corners below it, bottom band
            for piece, bx in (("bottomleft", x0), ("bottom", x0 + ML), ("bottomright", x0 + ML + C)):
                bw = boxes[piece][2]
                rect(piece, max(bx, wl), sb, min(bx + bw, wr) - max(bx, wl), y0 + H - sb, bot)
                rect(piece, max(bx, wl), wb, min(bx + bw, wr) - max(bx, wl), sb - wb, 'fill="#000" fill-opacity="%.3f"' % a)
            rect("bottomleft", x0, y0 + MT + C, wl - x0, sb - (y0 + MT + C), left)
            rect("bottomright", wr, y0 + MT + C, x0 + W - wr, sb - (y0 + MT + C), right)
            rect("bottomleft", x0, sb, wl - x0, y0 + H - sb, rad("bl", wl, sb, 0))
            rect("bottomright", wr, sb, x0 + W - wr, y0 + H - sb, rad("br", wr, sb, 0))

        # The window surface (or the black mask shape), with the top corners rounded.
        f = paint(fill)
        if r:
            arc = '<path d="M%s %s A%s %s 0 0 1 %s %s L%s %s L%s %s Z" %s/>'
            body["topleft"].append(arc % (wl, wt + r, r, r, wl + r, wt, wl + r, wt + r, wl, wt + r, f))
            body["topright"].append(arc.replace("0 0 1", "0 0 0") % (wr, wt + r, r, r, wr - r, wt, wr - r, wt + r, wr, wt + r, f))
        rect("topleft", wl + r, wt, x0 + ML - wl - r, r, f)
        rect("topright", x0 + ML + C, wt, wr - r - (x0 + ML + C), r, f)
        rect("topleft", wl, wt + r, x0 + ML - wl, y0 + MT - wt - r, f)
        rect("topright", x0 + ML + C, wt + r, wr - (x0 + ML + C), y0 + MT - wt - r, f)
        rect("top", x0 + ML, wt, C, y0 + MT - wt, f)
        rect("left", wl, y0 + MT, x0 + ML - wl, C, f)
        rect("right", x0 + ML + C, y0 + MT, wr - (x0 + ML + C), C, f)
        rect("center", x0 + ML, y0 + MT, C, C, f)
        for k, (bx, by, bw, bh) in boxes.items():
            self.parts.append('<g id="%s%s"><rect x="%s" y="%s" width="%s" height="%s" fill="none"/>%s</g>'
                              % (pre, k, bx, by, bw, bh, "".join(body[k])))

    def text(self):
        return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d">\n'
                '<!-- Generated by scripts/aurorae.py from scripts/palette.py; do not edit. -->\n'
                '<defs>%s</defs>\n%s\n</svg>\n'
                % (2 * self.ML + self.C, self.y, "".join(self.defs), "\n".join(self.parts)))


def decoration():
    fr = Frame()
    glass = (hx(TITLE), TITLE_ALPHA)
    fr.add("decoration", glass, 0.36)
    fr.add("decoration-inactive", glass, 0.20)
    fr.add("decoration-maximized", glass, 0, rounded=False)
    fr.add("decoration-maximized-inactive", glass, 0, rounded=False)
    fr.add("mask", "#000000", 0)        # KWin's blur region: the window shape (nothing below it)
    return fr.text()


# --------------------------------------------------------------------- buttons
G = 'fill="none" stroke="{c}" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"'
GLYPHS = {
    "minimize": '<path d="M10.5 15H19.5" %s/>' % G,
    "maximize": '<rect x="10.5" y="10.5" width="9" height="9" rx="2" %s/>' % G,
    "restore": '<rect x="10" y="12.5" width="7.5" height="7.5" rx="1.8" %s/><path d="M12.5 10H18a2 2 0 0 1 2 2v5.5" %s/>' % (G, G),
    "close": '<path d="M11 11L19 19M19 11L11 19" %s/>' % G,
    "keepabove": '<path d="M11 17.5L15 13.5L19 17.5M11 11H19" %s/>' % G,
    "keepbelow": '<path d="M11 12.5L15 16.5L19 12.5M11 19H19" %s/>' % G,
    "alldesktops": ''.join('<circle cx="%s" cy="%s" r="1.7" fill="{c}"/>' % xy
                           for xy in ((12, 12), (18, 12), (12, 18), (18, 18))),
    "shade": '<path d="M11 11.5H19M11 18L15 14.5L19 18" %s/>' % G,
    "help": '<path d="M12.6 12.6a2.5 2.5 0 1 1 3.4 2.3c-.7.3-1 .8-1 1.5v.4" %s/><circle cx="15" cy="19.4" r="1" fill="{c}"/>' % G,
}
TOGGLES = {"keepabove", "keepbelow", "alldesktops", "shade"}


def button(kind):
    rest, rest_in = n(22), n(17)                       # surface container highest / high
    tonal, on_tonal = s(30), s(90)
    if kind == "close":
        hover, on_hover = e(80), e(20)
        press, on_press = e(70), e(20)
    else:
        hover, on_hover = tonal, on_tonal
        if kind in TOGGLES:                            # pressed is also the "on" state
            press, on_press = p(80), p(20)
        else:
            press, on_press = mix(tonal, on_tonal, 0.12), on_tonal
    dim = lambda a: (hx(ON_SURFACE), a)               # noqa: E731
    states = {
        "active": (rest, hx(ON_VARIANT)),
        "hover": (hover, hx(on_hover)),
        "pressed": (press, hx(on_press)),
        "deactivated": (rest_in, dim(0.30)),
        "inactive": (rest_in, dim(0.50)),
        "hover-inactive": (hover, hx(on_hover)),
        "pressed-inactive": (press, hx(on_press)),
        "deactivated-inactive": (rest_in, dim(0.25)),
    }
    parts = []
    for i, (st, (circle, glyph)) in enumerate(states.items()):
        x = i * (BUTTON + 6)
        if isinstance(glyph, tuple):
            col, alpha = glyph
            g = GLYPHS[kind].replace('stroke="{c}"', 'stroke="%s" stroke-opacity="%.2f"' % (col, alpha))
            g = g.replace('fill="{c}"', 'fill="%s" fill-opacity="%.2f"' % (col, alpha))
        else:
            g = GLYPHS[kind].replace("{c}", glyph)
        parts.append('<g id="%s-center" transform="translate(%d 0)"><rect width="%d" height="%d" fill="none"/>'
                     '<circle cx="15" cy="15" r="%d" fill="%s"/>%s</g>' % (st, x, BUTTON, BUTTON, CIRCLE, hx(circle), g))
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d">\n'
            '<!-- Generated by scripts/aurorae.py from scripts/palette.py; do not edit. -->\n%s\n</svg>\n'
            % (len(states) * (BUTTON + 6), BUTTON, "\n".join(parts)))


def rc():
    rgb = lambda c: "%d,%d,%d" % c                    # noqa: E731
    return """# Generated by scripts/aurorae.py; do not edit.
[General]
ActiveTextColor={active}
InactiveTextColor={inactive}
TitleAlignment=Center
TitleVerticalAlignment=Center
Animation=150
UseTextShadow=false

[Layout]
BorderLeft=0
BorderRight=0
BorderBottom=0
TitleEdgeTop={edge}
TitleEdgeBottom={edge}
TitleEdgeLeft=8
TitleEdgeRight=8
TitleEdgeTopMaximized={edge}
TitleEdgeBottomMaximized={edge}
TitleEdgeLeftMaximized=8
TitleEdgeRightMaximized=8
TitleBorderLeft=10
TitleBorderRight=10
TitleHeight={title}
ButtonWidth={button}
ButtonHeight={button}
ButtonSpacing=4
ButtonMarginTop=0
ButtonMarginTopMaximized=0
ExplicitButtonSpacer=10
PaddingTop={pt}
PaddingBottom={pb}
PaddingLeft={px}
PaddingRight={px}
""".format(active=rgb(ON_SURFACE), inactive=rgb(mix(TITLE, ON_SURFACE, 0.55)), edge=TITLE_EDGE,
           title=TITLE_H, button=BUTTON, pt=PAD_T, pb=PAD_B, px=PAD_X)


def main():
    if len(sys.argv) != 2:
        sys.exit("usage: aurorae.py <output dir>")
    d = sys.argv[1]
    os.makedirs(d, exist_ok=True)
    files = {"decoration.svg": decoration(), ID + "rc": rc()}
    for kind in GLYPHS:
        files[kind + ".svg"] = button(kind)
    meta = {"KPackageStructure": "KWin/Aurorae",
            "KPlugin": {"Id": ID, "Name": NAME, "Description": "Material 3 glass title bars in the Kiln palette",
                        "License": "MIT", "Authors": [{"Name": "Kiln Linux"}], "Version": "1.0"}}
    files["metadata.json"] = json.dumps(meta, indent=2) + "\n"
    for name, text in files.items():
        with open(os.path.join(d, name), "w") as fh:
            fh.write(text)


if __name__ == "__main__":
    main()

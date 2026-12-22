#!/usr/bin/env python3
"""Kvantum theme "KilnM3": Material 3 controls for Qt Widgets apps.

Every colour comes from scripts/palette.py (Material 3 dark roles), so a new
seed changes the theme. scripts/install-theme.sh runs this at build time:

  scripts/kvantum.py <dir>     # writes <dir>/KilnM3.kvconfig and <dir>/KilnM3.svg

Shapes follow Kvantum's theme format (Kvantum/doc/Theme-Making.pdf): each
element is a 9-slice frame (-top, -topleft, ...) plus an interior, per state.
Rounded "pill" widgets use frame expansion; outlined and filled fields that
need a crisp edge at any size also get "expand-" and "border-" objects.
Original artwork: drawn here from rectangles, arcs and strokes.
"""
import math
import os
import sys

sys.dont_write_bytecode = True   # no __pycache__ in the repo at build time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import palette  # noqa: E402

NAME = "KilnM3"
P = palette.scheme()


def hx(rgb):
    return "#%02x%02x%02x" % rgb


def mix(a, b, t):
    """a with b laid over it at opacity t (a Material state layer)."""
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


# Material 3 dark roles from the tonal palettes.
n, nv, p, s, e = P["neutral"], P["neutral-variant"], P["primary"], P["secondary"], P["error"]
R = {
    "surface": n(6), "surfaceLowest": n(4), "surfaceLow": n(10), "surfaceContainer": n(12),
    "surfaceHigh": n(17), "surfaceHighest": n(22), "surfaceBright": n(24),
    "onSurface": n(95), "onSurfaceVariant": nv(80), "outline": nv(60), "outlineVariant": nv(30),
    "primary": p(80), "onPrimary": p(20), "primaryContainer": p(30), "onPrimaryContainer": p(90),
    "secondaryContainer": s(30), "onSecondaryContainer": s(90),
    "tertiary": P["tertiary"](80), "error": e(80),
}
WINDOW = R["surfaceLow"]          # matches the Mars colour scheme's window (neutral 10)


def c(role):
    return hx(R[role])


# ---------------------------------------------------------------- SVG drawing
out = []          # SVG fragments
cursor = [0, 0]   # next free cell in a simple grid, so objects do not overlap


def cell(size):
    x, y = cursor
    cursor[0] += size + 8
    if cursor[0] > 1600:
        cursor[0] = 0
        cursor[1] += 80
    return x, y


def paint(fill):
    """fill: None (transparent), '#rrggbb' or ('#rrggbb', alpha)."""
    if fill is None:
        return 'fill="#000000" fill-opacity="0"'
    if isinstance(fill, tuple):
        return 'fill="%s" fill-opacity="%.3f"' % fill
    return 'fill="%s"' % fill


def frame(name, f, fill, border=None, bw=0, interior=True):
    """A 9-slice element: corners are quarter circles of radius f.

    fill / border take paint() values; bw is the border width inside the frame."""
    x, y = cell(f * 2 + 8)
    w = 8
    X, Y = x + f, y + f            # interior origin
    ids = []

    def g(id_, body):
        out.append('<g id="%s">%s</g>' % (id_, body))
        ids.append(id_)

    def corner(cx, cy, sx, sy):
        # quarter disc of radius f centred on the inner corner (cx, cy), facing (sx, sy)
        ox, oy = cx + sx * f, cy + sy * f
        sweep = 0 if sx * sy < 0 else 1

        def disc(r):
            return "M%s %s L%s %s A%s %s 0 0 %d %s %s Z" % (cx, cy, cx + sx * r, cy, r, r, sweep, cx, cy + sy * r)

        if border and bw < f:
            r = f - bw
            # the border as a ring (outer arc out, inner arc back), the fill inside it
            ringd = "M%s %s A%s %s 0 0 %d %s %s L%s %s A%s %s 0 0 %d %s %s Z" % (
                ox, cy, f, f, sweep, cx, oy, cx, cy + sy * r, r, r, 1 - sweep, cx + sx * r, cy)
            body = '<path d="%s" %s/><path d="%s" %s/>' % (ringd, paint(border), disc(r), paint(fill))
        else:
            body = '<path d="%s" %s/>' % (disc(f), paint(border if border else fill))
        # an invisible square fixes the object's bounds to the full f x f cell
        return '<rect x="%s" y="%s" width="%s" height="%s" fill="none"/>' % (
            min(cx, ox), min(cy, oy), f, f) + body

    def side(rx, ry, rw, rh, edge):
        if not (border and bw):
            return '<rect x="%s" y="%s" width="%s" height="%s" %s/>' % (rx, ry, rw, rh, paint(fill))
        # border strip on the outer edge, fill on the rest (no double alpha)
        if edge == "top":
            b, f_ = (rx, ry, rw, bw), (rx, ry + bw, rw, rh - bw)
        elif edge == "bottom":
            b, f_ = (rx, ry + rh - bw, rw, bw), (rx, ry, rw, rh - bw)
        elif edge == "left":
            b, f_ = (rx, ry, bw, rh), (rx + bw, ry, rw - bw, rh)
        else:
            b, f_ = (rx + rw - bw, ry, bw, rh), (rx, ry, rw - bw, rh)
        body = '<rect x="%s" y="%s" width="%s" height="%s" fill="none"/>' % (rx, ry, rw, rh)
        body += '<rect x="%s" y="%s" width="%s" height="%s" %s/>' % (b + (paint(border),))
        if f_[2] > 0 and f_[3] > 0:
            body += '<rect x="%s" y="%s" width="%s" height="%s" %s/>' % (f_ + (paint(fill),))
        return body

    g(name + "-topleft", corner(X, Y, -1, -1))
    g(name + "-topright", corner(X + w, Y, 1, -1))
    g(name + "-bottomleft", corner(X, Y + w, -1, 1))
    g(name + "-bottomright", corner(X + w, Y + w, 1, 1))
    g(name + "-top", side(X, y, w, f, "top"))
    g(name + "-bottom", side(X, Y + w, w, f, "bottom"))
    g(name + "-left", side(x, Y, f, w, "left"))
    g(name + "-right", side(X + w, Y, f, w, "right"))
    if interior:
        g(name, '<rect x="%s" y="%s" width="%s" height="%s" %s/>' % (X, Y, w, w, paint(fill)))


def element(name, f, states, border_states=None, bw=0, expand=True, interior=True):
    """states: {state: fill}; border_states: {state: border} for outlined/focused looks."""
    for st, fill in states.items():
        b = (border_states or {}).get(st)
        frame("%s-%s" % (name, st), f, fill, b, bw, interior)
        if expand:
            if b is not None:
                # flat shapes for full/partial rounding, drawn inside a "border-" shape
                frame("expand-%s-%s" % (name, st), f, fill)
                frame("border-%s-%s" % (name, st), f, b)
            else:
                # marker: round big widgets partially with the usual objects
                x, y = cell(4)
                out.append('<rect id="expand-%s-%s" x="%s" y="%s" width="4" height="4"/>' % (name, st, x, y))


def icon(id_, size, body):
    x, y = cell(size)
    out.append('<g id="%s" transform="translate(%s %s)"><rect width="%s" height="%s" fill="none"/>%s</g>'
               % (id_, x, y, size, size, body))


def overlay(role, alpha):
    return (c(role), alpha)


# ---------------------------------------------------------------- elements
STATE_LAYER = {"focused": 0.08, "pressed": 0.12}

# Filled-tonal push buttons; toggled (checked) buttons are filled primary. The
# default button has a bold label (its text colour cannot differ).
tonal = R["secondaryContainer"]
element("button", 6, {
    "normal": hx(tonal),
    "focused": hx(mix(tonal, R["onSecondaryContainer"], STATE_LAYER["focused"])),
    "pressed": hx(mix(tonal, R["onSecondaryContainer"], STATE_LAYER["pressed"])),
    "toggled": c("primary"),
    "disabled": hx(mix(WINDOW, R["onSurface"], 0.12)),
})

# Keyboard focus on button-like widgets: a primary ring. Drawn at 12 px so the
# stroke stays thin when Kvantum scales the corners up into a pill.
for el in ("button", "tbutton", "tab", "combo"):
    frame(el + "-focus", 12, None, c("primary"), 1.6, interior=False)
    frame("expand-" + el + "-focus", 12, None, c("primary"), 1.6, interior=False)

# Combo boxes: Material's filled dropdown, the same fill as text fields (so an
# editable combo's text area blends in); a primary ring while the list is open.
# Kvantum has no per-button variants, and outlined pills need an opaque fill
# under the "border-" shape, so the outlined look is not used for widgets here.
field = R["surfaceHighest"]
element("combo", 6, {
    "normal": hx(field),
    "focused": hx(mix(field, R["onSurface"], STATE_LAYER["focused"])),
    "pressed": hx(mix(field, R["onSurface"], STATE_LAYER["pressed"])),
    "toggled": hx(field),
    "disabled": hx(mix(WINDOW, R["onSurface"], 0.04)),
}, {
    "normal": hx(field),
    "focused": hx(mix(field, R["onSurface"], STATE_LAYER["focused"])),
    "pressed": hx(mix(field, R["onSurface"], STATE_LAYER["pressed"])),
    "toggled": c("primary"),
    "disabled": hx(mix(WINDOW, R["onSurface"], 0.04)),
}, bw=2)

# Filled text fields: a 2 px primary ring when focused.
field = R["surfaceHighest"]
element("lineedit", 6, {
    "normal": hx(field), "focused": hx(field), "disabled": hx(mix(WINDOW, R["onSurface"], 0.04)),
}, {
    "normal": hx(field), "focused": c("primary"), "disabled": hx(mix(WINDOW, R["onSurface"], 0.04)),
}, bw=2)

# Icon and toolbar buttons: no fill until hovered; checked ones are tonal.
element("tbutton", 6, {
    "normal": None,
    "focused": overlay("onSurface", STATE_LAYER["focused"]),
    "pressed": overlay("onSurface", STATE_LAYER["pressed"]),
    "toggled": hx(tonal),
    "disabled": None,
})

# Tabs: pills, the current one tonal (like filter chips in Kiln Hub).
element("tab", 6, {
    "normal": None,
    "focused": overlay("onSurface", STATE_LAYER["focused"]),
    "pressed": overlay("onSurface", STATE_LAYER["pressed"]),
    "toggled": hx(tonal),
    "disabled": None,
})
frame("tabframe-normal", 10, c("surfaceContainer"))
frame("tabbarframe-normal", 2, None)

# Menus: rounded, a hairline in outline-variant; Kvantum adds translucency and blur.
frame("menu-normal", 10, c("surfaceContainer"), (c("outlineVariant"), 0.7), 1)
element("menuitem", 6, {
    "normal": None,
    "pressed": overlay("onSurface", 0.10),       # Kvantum's state for a hovered item
    "toggled": overlay("onSurface", 0.10),
})
element("menubaritem", 6, {
    "normal": None,
    "pressed": overlay("onSurface", 0.10),
    "toggled": overlay("onSurface", 0.12),
})

# Lists and trees: hover layer, tonal selection.
element("itemview", 6, {
    "normal": None,
    "focused": overlay("onSurface", 0.06),
    "pressed": hx(mix(tonal, R["onSecondaryContainer"], 0.08)),
    "toggled": hx(tonal),
})

# Containers and other frames.
frame("common-normal", 1, None, (c("outlineVariant"), 0.8), 1, interior=False)
frame("group-normal", 8, c("surfaceContainer"))
x, y = cell(4)
out.append('<rect id="expand-group-normal" x="%s" y="%s" width="4" height="4"/>' % (x, y))
frame("tooltip-normal", 8, c("surfaceHighest"), (c("outlineVariant"), 0.6), 1)
frame("focus", 8, None, c("primary"), 2, interior=False)   # rounded keyboard-focus ring (item views)
element("header", 2, {
    "normal": None,
    "focused": overlay("onSurface", 0.06),
    "pressed": overlay("onSurface", 0.10),
    "toggled": None,
}, expand=False)

# Scrollbars: a thin pill, no groove.
element("scrollbarslider", 5, {
    "normal": overlay("onSurfaceVariant", 0.40),
    "focused": overlay("onSurfaceVariant", 0.65),
    "pressed": overlay("onSurfaceVariant", 0.85),
    "disabled": None,
}, expand=False, interior=False)

# Slider: secondary-container track, primary fill (Kvantum draws the filled part "toggled").
element("slider", 2, {
    "normal": hx(tonal), "toggled": c("primary"), "disabled": (c("onSurface"), 0.12),
}, expand=False)

# Progress bar: same colours as the slider.
element("progress", 3, {"normal": hx(tonal), "disabled": (c("onSurface"), 0.12)}, expand=False)
element("progress-pattern", 3, {"normal": c("primary"), "disabled": (c("onSurface"), 0.38)}, expand=False)


# ---------------------------------------------------------------- indicators
def circle(cx, cy, r, fill):
    return '<circle cx="%s" cy="%s" r="%s" %s/>' % (cx, cy, r, paint(fill))


# Slider handle: a primary disc with a halo when hovered or pressed.
icon("slidercursor-normal", 20, circle(10, 10, 7, c("primary")))
icon("slidercursor-focused", 20, circle(10, 10, 10, (c("primary"), 0.22)) + circle(10, 10, 7, c("primary")))
icon("slidercursor-pressed", 20, circle(10, 10, 10, (c("primary"), 0.34)) + circle(10, 10, 7, c("primary")))
icon("slidercursor-disabled", 20, circle(10, 10, 7, (c("onSurface"), 0.38)))

CHECK = '<path d="M5 9.4l2.7 2.7L13.2 6.6" fill="none" stroke="%s" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>'
DASH = '<path d="M5.5 9h7" stroke="%s" stroke-width="2" stroke-linecap="round"/>'


def box(fill=None, stroke=None, mark=""):
    body = '<rect x="2" y="2" width="14" height="14" rx="3" '
    if stroke:
        body += 'fill="none" stroke="%s" stroke-width="2" ' % stroke[0] + (
            'stroke-opacity="%s" ' % stroke[1] if len(stroke) > 1 else "")
        body = body.replace('x="2" y="2" width="14" height="14"', 'x="3" y="3" width="12" height="12"')
        body = body.replace('rx="3"', 'rx="2"')
    else:
        body += paint(fill) + " "
    return body + "/>" + mark


def ring(stroke, dot=None):
    body = '<circle cx="9" cy="9" r="7" fill="none" stroke="%s" stroke-width="2"%s/>' % (
        stroke[0], ' stroke-opacity="%s"' % stroke[1] if len(stroke) > 1 else "")
    if dot:
        body += circle(9, 9, 4, dot)
    return body


dim = (c("onSurface"), 0.38)
for prefix in ("", "menu-", "item-"):
    cb, rd = prefix + "checkbox", prefix + "radio"
    icon(cb + "-normal", 18, box(stroke=(c("onSurfaceVariant"),)))
    icon(cb + "-focused", 18, box(stroke=(c("onSurface"),)))
    icon(cb + "-pressed", 18, box(stroke=(c("onSurface"),)))
    icon(cb + "-disabled", 18, box(stroke=dim))
    for st in ("normal", "focused", "pressed"):
        icon(cb + "-checked-" + st, 18, box(fill=c("primary"), mark=CHECK % c("onPrimary")))
        icon(cb + "-tristate-" + st, 18, box(fill=c("primary"), mark=DASH % c("onPrimary")))
    icon(cb + "-checked-disabled", 18, box(fill=dim, mark=CHECK % c("surface")))
    icon(cb + "-tristate-disabled", 18, box(fill=dim, mark=DASH % c("surface")))
    icon(rd + "-normal", 18, ring((c("onSurfaceVariant"),)))
    icon(rd + "-focused", 18, ring((c("onSurface"),)))
    icon(rd + "-pressed", 18, ring((c("onSurface"),)))
    icon(rd + "-disabled", 18, ring(dim))
    for st in ("normal", "focused", "pressed"):
        icon(rd + "-checked-" + st, 18, ring((c("primary"),), c("primary")))
    icon(rd + "-checked-disabled", 18, ring(dim, dim))


def chevron(d, colour):
    pts = {"down": "M3 4.5l3.5 3.5 3.5-3.5", "up": "M3 7.5l3.5-3.5 3.5 3.5",
           "right": "M4.5 3l3.5 3.5-3.5 3.5", "left": "M7.5 3l-3.5 3.5 3.5 3.5"}[d]
    col, alpha = colour if isinstance(colour, tuple) else (colour, 1)
    return ('<path d="%s" fill="none" stroke="%s" stroke-opacity="%s" stroke-width="1.6" '
            'stroke-linecap="round" stroke-linejoin="round"/>' % (pts, col, alpha))


ARROW = {"normal": c("onSurfaceVariant"), "focused": c("onSurface"), "pressed": c("onSurface"),
         "toggled": c("onPrimary"), "disabled": dim}
for prefix in ("arrow", "flat-arrow"):
    for d in ("up", "down", "left", "right"):
        for st, col in ARROW.items():
            icon("%s-%s-%s" % (prefix, d, st), 13, '<g transform="translate(0.5 0.5)">%s</g>' % chevron(d, col))

# Inline spin box buttons: plus and minus.
for st, col in ARROW.items():
    a = 1 if not isinstance(col, tuple) else col[1]
    cc = col if not isinstance(col, tuple) else col[0]
    line = 'stroke="%s" stroke-opacity="%s" stroke-width="1.6" stroke-linecap="round"' % (cc, a)
    icon("iarrow-plus-" + st, 12, '<path d="M2.5 6h7M6 2.5v7" %s/>' % line)
    icon("iarrow-minus-" + st, 12, '<path d="M2.5 6h7" %s/>' % line)
    icon("iarrow-up-" + st, 12, chevron("up", col))
    icon("iarrow-down-" + st, 12, chevron("down", col))

# Tree expanders: chevrons.
for st, col in ARROW.items():
    if st == "toggled":
        continue
    icon("tree-plus-" + st, 13, '<g transform="translate(0.5 0.5)">%s</g>' % chevron("right", col))
    icon("tree-minus-" + st, 13, '<g transform="translate(0.5 0.5)">%s</g>' % chevron("down", col))

# Tab close buttons.
X = '<path d="M4 4l6 6M10 4l-6 6" stroke="%s" stroke-opacity="%s" stroke-width="1.6" stroke-linecap="round"/>'
icon("tab-close-normal", 14, X % (c("onSurfaceVariant"), 1))
icon("tab-close-focused", 14, circle(7, 7, 7, (c("onSurface"), 0.12)) + X % (c("onSurface"), 1))
icon("tab-close-pressed", 14, circle(7, 7, 7, (c("onSurface"), 0.18)) + X % (c("onSurface"), 1))
icon("tab-close-toggled", 14, X % (c("onSecondaryContainer"), 1))
icon("tab-close-disabled", 14, X % (c("onSurface"), 0.38))

# Dial: a tonal disc, quiet notches, a primary handle.
icon("dial", 64, circle(32, 32, 30, hx(tonal)))
icon("dial-notches", 64, "".join(
    '<line x1="%.2f" y1="%.2f" x2="%.2f" y2="%.2f" stroke="%s" stroke-width="1.5" stroke-linecap="round"/>' % (
        32 + 29 * math.cos(math.radians(a_)), 32 + 29 * math.sin(math.radians(a_)),
        32 + 31.5 * math.cos(math.radians(a_)), 32 + 31.5 * math.sin(math.radians(a_)), c("onSurfaceVariant"))
    for a_ in range(0, 360, 30)))
icon("dial-handle", 10, circle(5, 5, 5, c("primary")))
icon("dial-focus", 64, '<circle cx="32" cy="32" r="31" fill="none" stroke="%s" stroke-width="1.6"/>' % c("primary"))

# Default button indicator: not used (the default button has its own tint).
icon("button-default-indicator", 8, "")


# ---------------------------------------------------------------- config
def kv_colour(role, alpha=None):
    v = c(role) if role in R else role
    return v if alpha is None else v + "%02x" % round(alpha * 255)


CONFIG = """# Generated by scripts/kvantum.py from scripts/palette.py; do not edit.
[%General]
author=Kiln Linux
comment=Material 3 controls in the Kiln palette (generated by scripts/kvantum.py)
x11drag=menubar_and_primary_toolbar
alt_mnemonic=true
left_tabs=false
attach_active_tab=false
mirror_doc_tabs=false
group_toolbar_buttons=false
toolbar_item_spacing=2
toolbar_interior_spacing=4
spread_progressbar=true
composite=true
menu_shadow_depth=0
tooltip_shadow_depth=0
spread_menuitems=true
scroll_width=10
scroll_arrows=false
scroll_min_extent=40
transient_scrollbar=true
transient_groove=true
slider_width=4
slider_handle_width=20
slider_handle_length=20
tickless_slider_handle_size=20
center_toolbar_handle=true
check_size=18
textless_progressbar=true
progressbar_thickness=6
menubar_mouse_tracking=true
toolbutton_style=0
click_behavior=0
translucent_windows=false
blurring=false
popup_blurring=true
reduce_menu_opacity=12
vertical_spin_indicators=false
inline_spin_indicators=true
inline_spin_separator=false
spin_button_width=28
fill_rubberband=true
merge_menubar_with_toolbar=false
small_icon_size=16
large_icon_size=32
button_icon_size=16
toolbar_icon_size=22
combo_as_lineedit=false
square_combo_button=false
combo_menu=true
hide_combo_checkboxes=true
combo_focus_rect=false
spread_header=true
layout_spacing=6
layout_margin=10
tooltip_delay=-1
submenu_overlap=0
submenu_delay=250
animate_states=true
tree_branch_line=false
groupbox_top_label=true
dialog_button_layout=0
no_inactiveness=true
no_window_pattern=true
respect_DE=true
scrollable_menu=true
scrollbar_in_view=true
contrast=1.00
intensity=1.00
saturation=1.00

[GeneralColors]
window.color={window}
base.color={surface}
alt.base.color={altbase}
button.color={tonal}
light.color={surfaceBright}
mid.light.color={surfaceHighest}
dark.color={surfaceLowest}
mid.color={surfaceHigh}
highlight.color={tonal}
inactive.highlight.color={tonal}
text.color={onSurface}
window.text.color={onSurface}
button.text.color={onTonal}
disabled.text.color={disabled}
tooltip.text.color={onSurface}
highlight.text.color={onTonal}
link.color={primary}
link.visited.color={tertiary}
progress.indicator.text.color={onSurface}

[Hacks]
transparent_ktitle_label=true
transparent_dolphin_view=false
transparent_menutitle=true
respect_darkness=true
force_size_grip=false
iconless_pushbutton=false
iconless_menu=false
disabled_icon_opacity=50
normal_default_pushbutton=false
single_top_toolbar=false
tint_on_mouseover=0
no_selection_tint=true
middle_click_scroll=false
kcapacitybar_as_progressbar=true

[PanelButtonCommand]
frame=true
frame.element=button
interior=true
interior.element=button
frame.top=6
frame.bottom=6
frame.left=6
frame.right=6
frame.expansion=64
indicator.element=arrow
indicator.size=12
text.normal.color={onTonal}
text.focus.color={onTonal}
text.press.color={onTonal}
text.toggle.color={onPrimary}
text.margin.top=3
text.margin.bottom=3
text.margin.left=10
text.margin.right=10
text.iconspacing=6
min_height=0
min_width=+1font
focusFrame=true

[PanelButtonTool]
inherits=PanelButtonCommand
text.margin.top=1
text.margin.bottom=1
frame.element=tbutton
interior.element=tbutton
text.normal.color={onSurface}
text.focus.color={onSurface}
text.press.color={onSurface}
text.toggle.color={onTonal}
text.margin.left=4
text.margin.right=4
min_width=0

[ToolbarButton]
inherits=PanelButtonTool
frame.element=tbutton
interior.element=tbutton

[DockTitle]
inherits=PanelButtonCommand
frame=false
interior=false
text.normal.color={onSurface}
text.bold=true

[Dock]
inherits=PanelButtonCommand
frame=false
interior=false

[IndicatorSpinBox]
inherits=PanelButtonTool
indicator.element=iarrow
indicator.size=12
frame.expansion=0

[RadioButton]
inherits=PanelButtonCommand
frame=false
interior.element=radio
text.normal.color={onSurface}
text.focus.color={onSurface}
text.margin.left=4
text.margin.right=4
min_width=0

[CheckBox]
inherits=PanelButtonCommand
frame=false
interior.element=checkbox
text.normal.color={onSurface}
text.focus.color={onSurface}
text.margin.left=4
text.margin.right=4
min_width=0

[Focus]
inherits=PanelButtonCommand
frame=true
frame.element=focus
interior=false
frame.top=8
frame.bottom=8
frame.left=8
frame.right=8
frame.expansion=0

[GenericFrame]
inherits=PanelButtonCommand
frame=true
interior=false
frame.element=common
interior.element=common
frame.top=1
frame.bottom=1
frame.left=1
frame.right=1
frame.expansion=0

[LineEdit]
inherits=PanelButtonCommand
text.margin.top=1
text.margin.bottom=1
frame.element=lineedit
interior.element=lineedit
frame.expanded.top=2
frame.expanded.bottom=2
frame.expanded.left=2
frame.expanded.right=2
text.normal.color={onSurface}
text.focus.color={onSurface}
text.margin.left=8
text.margin.right=8
min_width=0

[ToolbarLineEdit]
inherits=LineEdit

[SpinBox]
inherits=LineEdit

[DropDownButton]
inherits=PanelButtonTool
indicator.element=arrow-down
indicator.size=12
frame.expansion=0

[IndicatorArrow]
indicator.element=arrow
indicator.size=12

[ComboBox]
inherits=PanelButtonCommand
text.margin.top=1
text.margin.bottom=1
indicator.element=arrow-down
frame.element=combo
interior.element=combo
frame.expanded.top=2
frame.expanded.bottom=2
frame.expanded.left=2
frame.expanded.right=2
text.normal.color={onSurface}
text.focus.color={onSurface}
text.press.color={onSurface}
text.toggle.color={onSurface}
text.margin.left=12
text.margin.right=6
min_width=0

[ToolbarComboBox]
inherits=ComboBox

[ToolboxTab]
inherits=PanelButtonTool

[Tab]
inherits=PanelButtonCommand
text.margin.top=1
text.margin.bottom=1
frame.element=tab
interior.element=tab
indicator.element=tab
indicator.size=14
text.normal.color={onSurfaceVariant}
text.focus.color={onSurface}
text.press.color={onSurface}
text.toggle.color={onTonal}
text.margin.left=12
text.margin.right=12
min_width=+2font
focusFrame=true
frame.expansion=56

[TabFrame]
inherits=PanelButtonCommand
frame=true
interior=true
frame.element=tabframe
interior.element=tabframe
frame.top=10
frame.bottom=10
frame.left=10
frame.right=10
frame.expansion=0

[TabBarFrame]
inherits=PanelButtonCommand
frame=false
interior=false
frame.expansion=0

[TreeExpander]
inherits=PanelButtonCommand
frame=false
interior=false
indicator.size=12
indicator.element=tree

[HeaderSection]
inherits=PanelButtonCommand
frame.element=header
interior.element=header
frame.top=2
frame.bottom=2
frame.left=2
frame.right=2
frame.expansion=0
text.normal.color={onSurfaceVariant}
text.focus.color={onSurface}
text.press.color={onSurface}
text.toggle.color={onSurfaceVariant}
text.bold=false
min_width=0

[SizeGrip]
indicator.element=resize-grip

[Toolbar]
inherits=PanelButtonCommand
frame=false
interior=false
indicator.element=toolbar
indicator.size=5
text.normal.color={onSurface}
frame.expansion=0

[MenuBar]
inherits=PanelButtonCommand
frame=false
interior=false
frame.expansion=0

[MenuBarItem]
inherits=PanelButtonCommand
frame=true
interior=true
frame.element=menubaritem
interior.element=menubaritem
frame.expansion=30
text.normal.color={onSurface}
text.focus.color={onSurface}
text.press.color={onSurface}
text.toggle.color={onSurface}
text.margin.left=6
text.margin.right=6
min_width=0
min_height=0

[Menu]
inherits=PanelButtonCommand
frame=true
interior=true
frame.element=menu
interior.element=menu
frame.top=10
frame.bottom=10
frame.left=8
frame.right=8
frame.expansion=0
text.normal.color={onSurface}

[MenuItem]
inherits=PanelButtonCommand
frame=true
interior=true
frame.element=menuitem
interior.element=menuitem
indicator.element=arrow
frame.expansion=22
text.normal.color={onSurface}
text.focus.color={onSurface}
text.press.color={onSurface}
text.toggle.color={onSurface}
text.margin.top=3
text.margin.bottom=3
text.margin.left=6
text.margin.right=6
min_width=0
min_height=+0.4font

[TitleBar]
inherits=PanelButtonCommand
frame=false
interior=false
text.normal.color={onSurfaceVariant}
text.focus.color={onSurface}

[ItemView]
inherits=PanelButtonCommand
frame.element=itemview
interior.element=itemview
frame.expansion=24
text.normal.color={onSurface}
text.focus.color={onSurface}
text.press.color={onTonal}
text.toggle.color={onTonal}
text.margin.top=2
text.margin.bottom=2
text.margin.left=4
text.margin.right=4
min_width=0
min_height=0

[Splitter]
indicator.size=24

[Scrollbar]
inherits=PanelButtonCommand
indicator.element=arrow
indicator.size=10

[ScrollbarSlider]
inherits=PanelButtonCommand
frame.element=scrollbarslider
interior=false
frame.top=5
frame.bottom=5
frame.left=5
frame.right=5
frame.expansion=0

[ScrollbarGroove]
inherits=PanelButtonCommand
frame=false
interior=false
frame.expansion=0

[Slider]
inherits=PanelButtonCommand
frame.element=slider
interior.element=slider
frame.top=2
frame.bottom=2
frame.left=2
frame.right=2
frame.expansion=0
focusFrame=false

[SliderCursor]
inherits=PanelButtonCommand
frame=false
interior.element=slidercursor
frame.expansion=0

[Progressbar]
inherits=PanelButtonCommand
frame.element=progress
interior.element=progress
frame.top=3
frame.bottom=3
frame.left=3
frame.right=3
frame.expansion=0
text.normal.color={onSurface}
text.focus.color={onSurface}

[ProgressbarContents]
inherits=Progressbar
frame.element=progress-pattern
interior.element=progress-pattern

[GroupBox]
inherits=GenericFrame
frame=true
interior=true
frame.element=group
interior.element=group
frame.top=8
frame.bottom=8
frame.left=8
frame.right=8
frame.expansion=24
text.normal.color={onSurface}
text.focus.color={onSurface}
text.press.color={onSurface}
text.bold=true

[ToolTip]
inherits=GenericFrame
frame=true
interior=true
frame.element=tooltip
interior.element=tooltip
frame.top=8
frame.bottom=8
frame.left=8
frame.right=8
text.normal.color={onSurface}

[StatusBar]
inherits=GenericFrame
frame=false
interior=false

[Window]
interior=false
frame=false

[Dialog]
inherits=Window
"""


def main():
    if len(sys.argv) != 2:
        sys.exit("usage: kvantum.py <output dir>")
    d = sys.argv[1]
    os.makedirs(d, exist_ok=True)
    colours = {k: c(k) for k in R}
    colours.update(window=hx(WINDOW), altbase=hx(mix(R["surface"], R["surfaceLow"], 0.6)),
                   tonal=c("secondaryContainer"), onTonal=c("onSecondaryContainer"),
                   disabled=kv_colour("onSurface", 0.60))
    with open(os.path.join(d, NAME + ".kvconfig"), "w") as fh:
        fh.write(_fill(CONFIG, colours))
    with open(os.path.join(d, NAME + ".svg"), "w") as fh:
        fh.write('<svg xmlns="http://www.w3.org/2000/svg" width="1700" height="%d">\n'
                 '<!-- Generated by scripts/kvantum.py from scripts/palette.py; do not edit. -->\n%s\n</svg>\n'
                 % (cursor[1] + 100, "\n".join(out)))


def _fill(text, colours):
    for k, v in colours.items():
        text = text.replace("{%s}" % k, v)
    return text


if __name__ == "__main__":
    main()

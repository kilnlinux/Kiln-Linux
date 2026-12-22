#!/usr/bin/env python3
"""Installer slideshow images: crop real screenshots to one 16:10 size with
rounded corners, so show.qml only places a PNG on each slide.

Usage: scripts/slides.py <screenshot dir> [out dir]

Out dir defaults to the Calamares branding folder; the PNGs are committed.
Needs rsvg-convert (librsvg), as scripts/install-theme.sh does.

The screenshots are real renders, retaken when the look changes:
  desktop.png   Plasma session (1600x1000) with Kickoff open: Kiln theme from
                scripts/install-theme.sh, Colloid icons, firefox and alacritty installed
  apps.png      Kiln Hub (980x680, glass over the blurred wallpaper), Apps page,
  modules.png   Modules page and
  updates.png   Updates page, rendered off-screen with real kilnctl --json output
  terminal.png  the same Plasma session with Alacritty running
                kilnctl module list and pacman -Syu
"""
import os
import shutil
import struct
import subprocess
import sys
import tempfile

W, H = 1120, 700        # 16:10; drawn at about half size in the 900x600 installer
RADIUS = 20             # Tokens.radiusCard, in drawn pixels

# name: (x, y, width, height) of the source region; all 16:10.
CROPS = {
    "desktop": (0, 0, 1600, 1000),
    "apps": (0, 0, 980, 612),
    "modules": (0, 0, 980, 612),
    "updates": (0, 0, 980, 612),
    "terminal": (180, 90, 1240, 775),
}


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    src = sys.argv[1]
    here = os.path.dirname(os.path.abspath(__file__))
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(
        here, "..", "archiso/airootfs/etc/calamares/branding/kiln")
    r = RADIUS * 2      # the PNG is drawn at about half size
    with tempfile.TemporaryDirectory() as tmp:
        for name, (x, y, w, h) in CROPS.items():
            # rsvg only loads images from the wrapper's own folder
            shutil.copy(os.path.join(src, name + ".png"), os.path.join(tmp, name + ".png"))
            with open(os.path.join(tmp, name + ".png"), "rb") as f:
                iw, ih = struct.unpack(">II", f.read(24)[16:24])
            sx, sy = W / w, H / h
            svg = (
                f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}">'
                f'<clipPath id="c"><rect width="{W}" height="{H}" rx="{r}"/></clipPath>'
                f'<g clip-path="url(#c)"><g transform="scale({sx:.6f} {sy:.6f}) translate({-x} {-y})">'
                f'<image href="{name}.png" width="{iw}" height="{ih}"/>'
                f'</g></g></svg>'
            )
            wrap = os.path.join(tmp, name + ".svg")
            with open(wrap, "w") as f:
                f.write(svg)
            dest = os.path.join(out, f"slide-{name}.png")
            subprocess.run(["rsvg-convert", wrap, "-o", dest], check=True)
            print(dest)


if __name__ == "__main__":
    main()

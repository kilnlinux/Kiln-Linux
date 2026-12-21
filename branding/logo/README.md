# Logo

An orange planet cut by a curved gap from a red crescent, with a small red
moon. `source.png` is the owner's original (1254 px); the SVGs are redrawn from
circles fitted to its edges, not traced. Everything here except `source.png`
is written by `scripts/logo.py`: change the geometry or colours there and rerun it.

- `kiln.svg`: the app/OS icon (os-release LOGO=kiln, hicolor scalable, pixmaps,
  Calamares icon). Orange #F94C01, red #BE0112, moon #CF0714, transparent.
- `kiln-small.svg`: the same with a wider gap and a larger moon, so it still
  reads at 16-24 px (hicolor 16x16, 22x22, 24x24).
- `mark.svg`: the full-colour logo for any background (login screen, GRUB,
  installer, wallpapers).
- `mark-light.svg`, `mark-dark.svg`: one colour, light (#FFF4EE) for dark
  backgrounds and dark (#1C110B) for light ones.
- `logo.txt`: the logo in ASCII for fastfetch: `$1` the planet, `$2` the
  crescent and moon.

The palette (`scripts/palette.py`) is seeded from the planet's orange.

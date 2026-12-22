#!/usr/bin/env bash
# Install the Mars desktop theme into a staged archiso profile: wallpapers, a
# Plasma global theme and colour scheme, Alacritty and Konsole colours, window borders, the
# Kiln SDDM login screen, the installer and BIOS boot backgrounds, and the installed
# system's GRUB theme. Called by build-iso.sh as: install-theme.sh <profile> <accent r,g,b>
# Only adds files no package owns, so pacman never conflicts with them.
set -euo pipefail
cd "$(dirname "$0")/.."
stage=$1 accent_rgb=$2
root=$stage/airootfs
# shellcheck source=../branding/branding.env
. branding/branding.env
command -v rsvg-convert >/dev/null || { echo "install-theme: rsvg-convert missing (pacman -S librsvg)" >&2; exit 1; }
command -v grub-mkfont >/dev/null || { echo "install-theme: grub-mkfont missing (pacman -S grub freetype2)" >&2; exit 1; }
command -v python3 >/dev/null || { echo "install-theme: python3 missing (pacman -S python)" >&2; exit 1; }

default=mars                         # default wallpaper, by file name in branding/wallpapers
lnf=org.${DISTRO_ID}.desktop         # Plasma global theme id
scheme=${DISTRO_NAME}Mars            # colour scheme id
icons=Colloid-Orange-Dark            # icon theme (packages/colloid-icon-theme; inherits breeze)
declare -A title=([volcano]="Shield Volcano" [mars]="Mars" [strata]="Strata" [rings]="Throwing Rings"
                  [tenmoku]="Tenmoku" [ash]="Ash Glaze" [mark-dark]="Mark" [mark-light]="Mark Light")

# Wallpapers: Plasma wallpaper packages, /usr/share/wallpapers/<Name>-<file>/.
for src in branding/wallpapers/*.svg branding/wallpapers/*.png; do
    [[ -e $src ]] || continue
    n=$(basename "${src%.*}") id="${DISTRO_NAME}-$(basename "${src%.*}")"
    dir=$root/usr/share/wallpapers/$id/contents/images
    install -d "$dir"
    if [[ $src == *.svg ]]; then
        # Rendering a 4K SVG takes seconds; reuse the last render while the SVG is unchanged.
        cached=build/cache/wallpapers/$(sha256sum "$src" | cut -c1-16)-3840x2160.png
        if [[ ! -s $cached ]]; then
            install -d build/cache/wallpapers
            rsvg-convert -w 3840 -h 2160 "$src" -o "$cached.tmp" && mv "$cached.tmp" "$cached"
        fi
        install -m644 "$cached" "$dir/3840x2160.png"
    else
        size=$(file -b "$src" | grep -Eo '[0-9]+ x [0-9]+' | head -1 | tr -d ' ')
        [[ -n $size ]] || { echo "install-theme: cannot read size of $src" >&2; exit 1; }
        install -m644 "$src" "$dir/$size.png"
    fi
    printf '{"KPackageStructure":"Wallpaper/Images","KPlugin":{"Id":"%s","Name":"%s %s","License":"MIT","Authors":[{"Name":"%s"}]}}\n' \
        "$id" "$DISTRO_NAME" "${title[$n]:-$n}" "$DISTRO_PRETTY_NAME" > "$root/usr/share/wallpapers/$id/metadata.json"
done
default_img=$(find "$root/usr/share/wallpapers/${DISTRO_NAME}-$default/contents/images" -name '*.png' | head -1)
[[ -n $default_img ]] || { echo "install-theme: default wallpaper '$default' not found" >&2; exit 1; }
default_path=${default_img#"$root"}
# Stable name for the default wallpaper, used by Kiln Welcome's background.
install -d "$root/usr/share/$DISTRO_ID"
ln -sf "$default_path" "$root/usr/share/$DISTRO_ID/background.png"

# Colour scheme, also written into /etc/xdg/kdeglobals: KDE apps read colours
# from kdeglobals, the scheme file only names them in System Settings.
colors=$(sed -e "s|@ACCENT_RGB@|$accent_rgb|g" -e "s|@DISTRO_SHORT@|$DISTRO_NAME|g" branding/plasma/Mars.colors)
install -d "$root/usr/share/color-schemes"
printf '%s\n' "$colors" > "$root/usr/share/color-schemes/$scheme.colors"
{
    printf '\n[KDE]\nLookAndFeelPackage=%s\nDefaultDarkLookAndFeel=%s\nwidgetStyle=kvantum\n\n[Icons]\nTheme=%s\n\n' "$lnf" "$lnf" "$icons"
    # every group but [General]: kdeglobals already has its own [General]
    printf '%s\n' "$colors" | awk '/^\[/{skip=($0=="[General]")} !skip'
    printf '\n[General]\nColorScheme=%s\n' "$scheme"
} >> "$root/etc/xdg/kdeglobals"

# Global theme: Breeze with the Mars colours and default wallpaper. Anything not
# here falls back to Breeze (org.kde.breeze.desktop), as Breeze Dark does.
g=$root/usr/share/plasma/look-and-feel/$lnf
install -d "$g/contents/previews" "$g/contents/layouts"
# Default panels for new users: thin top bar and a centred dock (see the script).
sed "s|@DISTRO_ID@|$DISTRO_ID|g" branding/plasma/layout/org.kde.plasma.desktop-layout.js \
    > "$g/contents/layouts/org.kde.plasma.desktop-layout.js"
printf '{"KPackageStructure":"Plasma/LookAndFeel","KPlugin":{"Id":"%s","Name":"%s Mars","Description":"Breeze with %s Mars colours and wallpaper","License":"MIT","Authors":[{"Name":"%s"}]}}\n' \
    "$lnf" "$DISTRO_NAME" "$DISTRO_NAME" "$DISTRO_PRETTY_NAME" > "$g/metadata.json"
cat > "$g/contents/defaults" <<EOF
[kdeglobals][KDE]
widgetStyle=kvantum

[kdeglobals][General]
ColorScheme=$scheme

[kdeglobals][Icons]
Theme=$icons

[plasmarc][Theme]
name=kiln-m3

[Wallpaper]
Image=${DISTRO_NAME}-$default

[kcminputrc][Mouse]
cursorTheme=breeze_cursors

[kwinrc][org.kde.kdecoration2]
library=org.kde.kwin.aurorae
theme=__aurorae__svg__KilnM3

[ksplashrc][KSplash]
Theme=org.kde.breeze.desktop
EOF
# Smaller copies scale the finished wallpaper down: re-rendering its SVG small
# would run the relief lighting at low resolution and look harsh.
# shrink <out.png> <w> <h>: crops the 16:9 wallpaper to fill w x h.
shrink() {
    local out=$1 w=$2 h=$3 sw sh
    sw=$(( w * 9 > h * 16 ? w : h * 16 / 9 )); sh=$(( sw * 9 / 16 ))
    # rsvg only loads images from the wrapper's own folder, so write it beside the PNG
    local wrap=${default_img%/*}/.shrink.svg
    printf '<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s"><image href="%s" x="%s" y="%s" width="%s" height="%s" preserveAspectRatio="none"/></svg>' \
        "$w" "$h" "${default_img##*/}" $(( (w - sw) / 2 )) $(( (h - sh) / 2 )) "$sw" "$sh" > "$wrap"
    rsvg-convert "$wrap" -o "$out"
    rm -f "$wrap"
}
shrink "$g/contents/previews/preview.png" 640 360

# Login screen: branding/sddm/kiln, selected in airootfs/etc/sddm.conf.d/10-wayland.conf.
# credit: photo credit shown bottom right; needed for NASA images, empty for our own.
credit=""
t=$root/usr/share/sddm/themes/$DISTRO_ID
install -d "$t"
cp -r branding/sddm/kiln/. "$t/"
install -m644 branding/logo/mark.svg "$t/logo.svg"
printf '[General]\nbackground=%s\nlogo=logo.svg\nproductName=%s\ncredit=%s\n' \
    "$default_path" "$DISTRO_NAME" "$credit" > "$t/theme.conf"
sed -i "s|^Theme-Id=.*|Theme-Id=$DISTRO_ID|; s|^Name=.*|Name=$DISTRO_NAME|" "$t/metadata.desktop"

# Sora and Instrument Sans system-wide: the UI font (kdeglobals), the login screen and the Kiln apps find them by family name.
install -Dm644 -t "$root/usr/share/fonts/$DISTRO_ID" branding/sddm/kiln/fonts/*.woff2
install -Dm644 -t "$root/usr/share/licenses/$DISTRO_ID-fonts" branding/sddm/kiln/fonts/OFL-*.txt

# Alacritty, the default terminal: same colours and font as Konsole, glass opacity.
install -Dm644 branding/plasma/alacritty.toml "$root/etc/xdg/alacritty/alacritty.toml"

# Konsole (kept as a fallback): colours and default profile (IBM Plex Mono, from ttf-ibm-plex).
install -d "$root/usr/share/konsole"
sed "s|@DISTRO_SHORT@|$DISTRO_NAME|g" branding/plasma/Mars.colorscheme > "$root/usr/share/konsole/${scheme}.colorscheme"
sed "s|@DISTRO_SHORT@|$DISTRO_NAME|g" branding/plasma/konsole.profile > "$root/usr/share/konsole/${DISTRO_NAME}.profile"
printf '[Desktop Entry]\nDefaultProfile=%s.profile\n' "$DISTRO_NAME" > "$root/etc/xdg/konsolerc"

# Window borders (Breeze decoration settings).
install -m644 branding/plasma/kwinrc branding/plasma/breezerc "$root/etc/xdg/"
# Qt Widgets style: the KilnM3 Kvantum theme, generated from the palette (scripts/kvantum.py).
python3 scripts/kvantum.py "$root/usr/share/Kvantum/KilnM3"
install -d "$root/etc/xdg/Kvantum"
printf '[General]\ntheme=KilnM3\n' > "$root/etc/xdg/Kvantum/kvantum.kvconfig"
# Window decoration: Kiln M3 Aurorae theme (scripts/aurorae.py); kwinrc above selects it.
python3 scripts/aurorae.py "$root/usr/share/aurorae/themes/KilnM3"
# Plasma Style: Kiln M3 (scripts/plasma-style.py), also the default before the global theme applies.
python3 scripts/plasma-style.py "$root/usr/share/plasma/desktoptheme/kiln-m3"
printf '[Theme]\nname=kiln-m3\n' > "$root/etc/xdg/plasmarc"
# Lock screen: the default wallpaper too, not Breeze's.
printf '[Greeter][Wallpaper][org.kde.image][General]\nImage=file://%s\n' "$default_path" > "$root/etc/xdg/kscreenlockerrc"

# Installer slideshow background.
shrink "$root/etc/calamares/branding/kiln/slide.png" 1280 720
# Installer icon and logo (branding.desc), from branding/logo.
install -m644 branding/logo/kiln.svg "$root/etc/calamares/branding/kiln/icon.svg"
install -m644 branding/logo/mark.svg "$root/etc/calamares/branding/kiln/mark.svg"

# BIOS boot menu background: syslinux needs exactly 640x480.
shrink "$stage/syslinux/splash.png" 640 480

# Installed system's GRUB menu: branding/grub/kiln, turned on by the installer's postinstall.
# GRUB reads only its own PF2 fonts, made here from the login screen's fonts.
grub=$root/usr/share/grub/themes/$DISTRO_ID
install -d "$grub"
sed "s|@DISTRO_NAME@|$DISTRO_PRETTY_NAME|g" branding/grub/kiln/theme.txt > "$grub/theme.txt"
shrink "$grub/wallpaper.png" 1920 1080
# Darken toward the left where the menu sits (palette surface, neutral tone 6).
printf '<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1080"><defs><linearGradient id="g"><stop offset="0" stop-color="#1c110b" stop-opacity="0.94"/><stop offset="0.5" stop-color="#1c110b" stop-opacity="0.66"/><stop offset="1" stop-color="#1c110b" stop-opacity="0.2"/></linearGradient></defs><image href="wallpaper.png" width="1920" height="1080"/><rect width="1920" height="1080" fill="url(#g)"/></svg>' > "$grub/.bg.svg"
rsvg-convert "$grub/.bg.svg" -o "$grub/background.png"
rm -f "$grub/.bg.svg" "$grub/wallpaper.png"
rsvg-convert -h 52 branding/logo/mark.svg -o "$grub/mark.png"
# Selected entry: a surface plate with a primary edge on the left (9-slice). The left
# slices are 24 px wide: GRUB puts the text right after them, so they are its indent.
plate='<rect width="24" height="4" fill="#231916" fill-opacity="0.85"/>'
for s in n c s ne e se; do
    printf '<svg xmlns="http://www.w3.org/2000/svg" width="4" height="4">%s</svg>' "$plate" | rsvg-convert -o "$grub/select_$s.png"
done
for s in nw w sw; do
    printf '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="4">%s<rect width="3" height="4" fill="#ffb599"/></svg>' "$plate" | rsvg-convert -o "$grub/select_$s.png"
done
# Countdown line (see theme.txt): 2 px top edges, transparent centres.
px() { printf '<svg xmlns="http://www.w3.org/2000/svg" width="2" height="2"><rect width="2" height="2" fill="%s" fill-opacity="%s"/></svg>' "$1" "$2" | rsvg-convert -o "$grub/$3"; }
px '#fff4ee' 0.14 bar_n.png; px '#ffb599' 1 highlight_n.png
px '#000000' 0 bar_c.png; px '#000000' 0 highlight_c.png
# Editor and command line: a dark plate with a 2 px hairline.
for s in nw n ne w e sw s se; do px '#fff4ee' 0.14 "terminal_$s.png"; done
px '#1c110b' 0.92 terminal_c.png
glyphs=0x20-0x7E,0xA0-0x17F,0x2010-0x2027
grub-mkfont -r "$glyphs" -s 28 -o "$grub/sora-28.pf2" branding/sddm/kiln/fonts/sora.woff2
for size in 16 18 22; do
    grub-mkfont -r "$glyphs" -s "$size" -o "$grub/instrument-sans-$size.pf2" branding/sddm/kiln/fonts/instrument-sans.woff2
done

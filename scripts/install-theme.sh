#!/usr/bin/env bash
# Install the Mars desktop theme into a staged archiso profile: wallpapers, a
# Plasma global theme and colour scheme, Konsole colours, window borders, the
# Kiln SDDM login screen, and the installer and BIOS boot backgrounds. Called by build-iso.sh as: install-theme.sh <profile> <accent r,g,b>
# Only adds files no package owns, so pacman never conflicts with them.
set -euo pipefail
cd "$(dirname "$0")/.."
stage=$1 accent_rgb=$2
root=$stage/airootfs
# shellcheck source=../branding/branding.env
. branding/branding.env
command -v rsvg-convert >/dev/null || { echo "install-theme: rsvg-convert missing (pacman -S librsvg)" >&2; exit 1; }

default=mars                         # default wallpaper, by file name in branding/wallpapers
lnf=org.${DISTRO_ID}.desktop         # Plasma global theme id
scheme=${DISTRO_NAME}Mars            # colour scheme id
declare -A title=([volcano]="Shield Volcano" [mars]="Mars" [strata]="Strata" [rings]="Throwing Rings"
                  [tenmoku]="Tenmoku" [ash]="Ash Glaze" [mark-dark]="Mark" [mark-light]="Mark Light")

# Wallpapers: Plasma wallpaper packages, /usr/share/wallpapers/<Name>-<file>/.
for src in branding/wallpapers/*.svg branding/wallpapers/*.png; do
    [[ -e $src ]] || continue
    n=$(basename "${src%.*}") id="${DISTRO_NAME}-$(basename "${src%.*}")"
    dir=$root/usr/share/wallpapers/$id/contents/images
    install -d "$dir"
    if [[ $src == *.svg ]]; then
        rsvg-convert -w 3840 -h 2160 "$src" -o "$dir/3840x2160.png"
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
    printf '\n[KDE]\nLookAndFeelPackage=%s\n\n[Icons]\nTheme=breeze-dark\n\n' "$lnf"
    # every group but [General]: the AccentColor one is already in kdeglobals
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
widgetStyle=Breeze

[kdeglobals][General]
ColorScheme=$scheme

[kdeglobals][Icons]
Theme=breeze-dark

[plasmarc][Theme]
name=default

[Wallpaper]
Image=${DISTRO_NAME}-$default

[kcminputrc][Mouse]
cursorTheme=breeze_cursors

[kwinrc][org.kde.kdecoration2]
library=org.kde.breeze
theme=Breeze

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
install -m644 branding/logo/mark-light.svg "$t/logo.svg"
printf '[General]\nbackground=%s\nlogo=logo.svg\nproductName=%s\ncredit=%s\n' \
    "$default_path" "$DISTRO_NAME" "$credit" > "$t/theme.conf"
sed -i "s|^Theme-Id=.*|Theme-Id=$DISTRO_ID|; s|^Name=.*|Name=$DISTRO_NAME|" "$t/metadata.desktop"

# Konsole: colours and default profile (IBM Plex Mono, from ttf-ibm-plex).
install -d "$root/usr/share/konsole"
sed "s|@DISTRO_SHORT@|$DISTRO_NAME|g" branding/plasma/Mars.colorscheme > "$root/usr/share/konsole/${scheme}.colorscheme"
sed "s|@DISTRO_SHORT@|$DISTRO_NAME|g" branding/plasma/konsole.profile > "$root/usr/share/konsole/${DISTRO_NAME}.profile"
printf '[Desktop Entry]\nDefaultProfile=%s.profile\n' "$DISTRO_NAME" > "$root/etc/xdg/konsolerc"

# Window borders (Breeze decoration settings).
install -m644 branding/plasma/kwinrc branding/plasma/breezerc "$root/etc/xdg/"
# Lock screen: the default wallpaper too, not Breeze's.
printf '[Greeter][Wallpaper][org.kde.image][General]\nImage=file://%s\n' "$default_path" > "$root/etc/xdg/kscreenlockerrc"

# Installer slideshow background.
shrink "$root/etc/calamares/branding/kiln/slide.png" 1280 720

# BIOS boot menu background: syslinux needs exactly 640x480.
shrink "$stage/syslinux/splash.png" 640 480

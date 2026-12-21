#!/usr/bin/env bash
# Build the live ISO. Needs root (mkarchiso). Touches only ./build and ./out.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $EUID -eq 0 ]] || { echo "build-iso: run as root (sudo make iso)" >&2; exit 1; }
[[ -f repo/x86_64/kiln.db ]] || { echo "build-iso: local repo missing, run 'sudo make packages' first" >&2; exit 1; }
# shellcheck source=../branding/branding.env
. branding/branding.env

stage=build/profile
rm -rf "$stage" build/work
mkdir -p build out
# build/ itself (not its contents) stays the invoking user's: `make run` creates build/vm here.
[[ -z ${SUDO_UID:-} ]] || chown "$SUDO_UID:$SUDO_GID" build
cp -a archiso "$stage"
cp branding/branding.env "$stage/"
# linux-kiln takes an hour or more to build (sudo make packages ONLY=linux-kiln).
# Without it the ISO ships the stock kernel only: drop it from the package list
# and from the installer's copy list.
if ! tar -tzf repo/x86_64/kiln.db.tar.gz | grep -q '^linux-kiln-[0-9]'; then
    echo "build-iso: linux-kiln not in repo/, building with the stock kernel only" >&2
    sed -i '/^linux-kiln$/d' "$stage/packages.x86_64"
    sed -i '/vmlinuz-linux-kiln"$/,+2d' "$stage/airootfs/etc/calamares/modules/unpackfs.conf"
fi
# kiln-keyring exists once the signing key does (make keygen). Without it the
# ISO cannot verify the online [kiln] repo, so it ships without either.
if ! tar -tzf repo/x86_64/kiln.db.tar.gz | grep -q '^kiln-keyring-[0-9]'; then
    echo "build-iso: kiln-keyring not in repo/, building without the online [kiln] repo" >&2
    sed -i '/^kiln-keyring$/d' "$stage/packages.x86_64"
# Only point systems at the repo once it is published: an unreachable [kiln]
# would make every `pacman -Syu` fail.
elif curl -fsIL --max-time 15 "$DISTRO_REPO_URL/kiln.db" >/dev/null; then
    # pacman owns /etc/pacman.conf, so it cannot ship in airootfs (copied before
    # pacstrap); a hook adds [kiln] once pacman is installed, and on later
    # upgrades only if someone removed it.
    cat > "$stage/airootfs/etc/pacman.d/hooks/kiln-repo.hook" <<HOOK
[Trigger]
Operation = Install
Operation = Upgrade
Type = Package
Target = pacman

[Action]
Description = Adding the [kiln] repository to pacman.conf...
When = PostTransaction
Depends = grep
Exec = /bin/sh -c 'grep -q "^\\[kiln\\]" /etc/pacman.conf || printf "\\n[kiln]\\nServer = %s\\n" "$DISTRO_REPO_URL" >> /etc/pacman.conf'
HOOK
else
    echo "build-iso: $DISTRO_REPO_URL/kiln.db not reachable (run make publish); building without the online [kiln] repo" >&2
fi
# Local repo with our own packages (calamares). Build-time only: the ISO's
# /etc/pacman.conf comes from the pacman package, not from this file.
sed -i "/^\[core\]/i [kiln]\nSigLevel = Optional TrustAll\nServer = file://$PWD/repo/x86_64\n" "$stage/pacman.conf"
# Render branding placeholders (@DISTRO_NAME@, @ACCENT@, @ACCENT_HEX@ = without '#', ...).
h=${DISTRO_ACCENT#\#}; accent_rgb="$((16#${h:0:2})),$((16#${h:2:2})),$((16#${h:4:2}))"
grep -rlE '@(DISTRO_[A-Z_]+|ACCENT|ON_ACCENT|BG|FG)(_HEX|_RGB)?@' "$stage" | xargs -r sed -i \
  -e "s|@DISTRO_NAME@|${DISTRO_PRETTY_NAME}|g" -e "s|@DISTRO_SHORT_NAME@|${DISTRO_NAME}|g" -e "s|@DISTRO_ID@|${DISTRO_ID}|g" \
  -e "s|@DISTRO_CODENAME@|${DISTRO_CODENAME}|g" \
  -e "s|@DISTRO_HOME_URL@|${DISTRO_HOME_URL}|g" -e "s|@DISTRO_BUG_URL@|${DISTRO_BUG_URL}|g" \
  -e "s|@ON_ACCENT@|${DISTRO_ON_ACCENT}|g" \
  -e "s|@ACCENT@|${DISTRO_ACCENT}|g" -e "s|@ACCENT_HEX@|${DISTRO_ACCENT#\#}|g" -e "s|@ACCENT_RGB@|${accent_rgb}|g" \
  -e "s|@BG@|${DISTRO_BG}|g" -e "s|@BG_HEX@|${DISTRO_BG#\#}|g" \
  -e "s|@FG@|${DISTRO_FG}|g" -e "s|@FG_HEX@|${DISTRO_FG#\#}|g"

root=$stage/airootfs
install -Dm644 branding/logo/logo.txt "$root/usr/share/${DISTRO_ID}/logo"
install -Dm644 branding/logo/kiln.svg "$root/usr/share/icons/hicolor/scalable/apps/${DISTRO_ID}.svg"
# Small sizes get the drawing with a wider gap and larger moon (scripts/logo.py).
for s in 16 22 24; do
    install -Dm644 branding/logo/kiln-small.svg "$root/usr/share/icons/hicolor/${s}x${s}/apps/${DISTRO_ID}.svg"
done
# For tools that look up os-release LOGO in /usr/share/pixmaps rather than the icon theme.
install -Dm644 branding/logo/kiln.svg "$root/usr/share/pixmaps/${DISTRO_ID}.svg"
# Applied by airootfs/etc/pacman.d/hooks/os-release.hook (filesystem owns /usr/lib/os-release).
cat > "$root/usr/share/${DISTRO_ID}/os-release" <<OS
NAME="${DISTRO_PRETTY_NAME}"
PRETTY_NAME="${DISTRO_PRETTY_NAME} (${DISTRO_CODENAME})"
ID=${DISTRO_ID}
ID_LIKE=arch
VERSION="${DISTRO_CODENAME}"
VERSION_CODENAME=${DISTRO_CODENAME,,}
BUILD_ID=rolling
ANSI_COLOR="38;2;${accent_rgb//,/;}"
HOME_URL="${DISTRO_HOME_URL}"
BUG_REPORT_URL="${DISTRO_BUG_URL}"
LOGO=${DISTRO_ID}
OS
scripts/install-theme.sh "$stage" "$accent_rgb"

mkarchiso -v -r -w build/work -o out "$stage"
(cd out && sha256sum ./*.iso > SHA256SUMS)
# Hand results back to the invoking user.
[[ -n ${SUDO_UID:-} ]] && chown -R "$SUDO_UID:$SUDO_GID" out build/profile  # never build/chroot: it must stay root-owned
ls -lh out

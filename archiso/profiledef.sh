#!/usr/bin/env bash
# shellcheck disable=SC2034,SC1091
# branding.env is copied next to this file by scripts/build-iso.sh.
. "${BASH_SOURCE[0]%/*}/branding.env"

iso_name="${DISTRO_ID}"
iso_label="${DISTRO_ID^^}_$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y%m)"
iso_publisher="${DISTRO_PRETTY_NAME} <${DISTRO_HOME_URL}>"
iso_application="${DISTRO_PRETTY_NAME} Live Medium"
iso_version="$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y.%m.%d)"
install_dir="arch"
bootmodes=('bios.syslinux'
           'uefi.systemd-boot')
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
# zstd: ~8x faster to build than xz and faster to boot; the ISO is ~5% bigger.
airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' '15' '-b' '1M')
bootstrap_tarball_compression=('zstd' '-c' '-T0' '--auto-threads=logical' '--long' '-19')
file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/etc/sudoers.d/10-live"]="0:0:440"
  ["/root"]="0:0:750"
  ["/root/.automated_script.sh"]="0:0:755"
  ["/root/.gnupg"]="0:0:700"
  ["/usr/local/bin/choose-mirror"]="0:0:755"
  ["/usr/local/bin/Installation_guide"]="0:0:755"
  ["/usr/local/bin/livecd-sound"]="0:0:755"
  ["/usr/local/lib/installer/postinstall"]="0:0:755"
  ["/usr/local/lib/installer/set-session"]="0:0:755"
  ["/usr/local/lib/installer/setup-snapshots"]="0:0:755"
)

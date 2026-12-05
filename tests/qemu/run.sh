#!/usr/bin/env bash
# End-to-end test in QEMU (KVM):
#  1. boot the newest ISO, add script=http://10.0.2.2:8000/test.sh to the boot
#     entry with simulated keypresses; the live system fetches and runs it,
#     which runs `kiln-install --config install.cfg` on a blank virtio disk
#  2. boot the installed disk and screenshot it; desktops started from tty1
#     get logged in, open their terminal with Super+Return and must print
#     KILNTEST-BOOT-OK to serial (kiln list works, the window manager and its bar run)
# Environment: DESKTOP (twmx), FIRMWARE (uefi or bios), BOOTLOADER (systemd-boot
# on UEFI, grub on BIOS), FS (ext4 or btrfs), ENCRYPT (no or yes), KERNEL (linux),
# E2E_MEM and E2E_SMP (the VM's RAM and CPUs; 3G and 4), E2E_HEAVY=1 (XFCE: also
# open Firefox on a large page and measure memory again; needs internet).
# Screenshots and serial logs land in build/e2e/<desktop>-<firmware>-<bootloader>,
# plus -<fs>, -luks and -<kernel> when not the default. Needs qemu and edk2-ovmf.
set -Eeuo pipefail
cd "$(dirname "$0")/../.."
here=tests/qemu
DESKTOP=${DESKTOP:-twmx} FIRMWARE=${FIRMWARE:-uefi}
[[ $FIRMWARE == uefi ]] && default_loader=systemd-boot || default_loader=grub
BOOTLOADER=${BOOTLOADER:-$default_loader}
FS=${FS:-ext4} ENCRYPT=${ENCRYPT:-no} KERNEL=${KERNEL:-linux}
name=$DESKTOP-$FIRMWARE-$BOOTLOADER
[[ $FS == ext4 ]] || name+=-$FS
[[ $ENCRYPT == no ]] || name+=-luks
[[ $KERNEL == linux ]] || name+=-$KERNEL
[[ -z ${E2E_MEM:-} ]] || name+=-mem$E2E_MEM
D=$PWD/build/e2e/$name
iso=$(ls -t out/kilnlinux-*.iso | head -n1)
rm -rf "$D" && mkdir -p "$D"
qemu-img create -f qcow2 "$D/disk.qcow2" 20G >/dev/null
cp /usr/share/edk2/x64/OVMF_VARS.4m.fd "$D/vars-disk.fd"
cp "$here/test.sh" "$D/"
{
    cat "$here/install.cfg"
    printf 'DESKTOP=%s\nBOOTLOADER=%s\nFS=%s\nENCRYPT=%s\nKERNEL=(%s)\n' "$DESKTOP" "$BOOTLOADER" "$FS" "$ENCRYPT" "$KERNEL"
    [[ $ENCRYPT == no ]] || echo LUKS_PW=kilntest-luks
    [[ ${E2E_HEAVY:-} != 1 ]] || echo 'EXTRAS=(apps)'   # Firefox for the heavy step
} >"$D/install.cfg"

python3 -m http.server 8000 --bind 127.0.0.1 --directory "$D" >/dev/null 2>&1 &
http=$!
trap 'kill $http 2>/dev/null' EXIT
python3 "$here/e2e.py" "$D" "$iso" install "$FIRMWARE" "$DESKTOP" "$ENCRYPT"
python3 "$here/e2e.py" "$D" none boot "$FIRMWARE" "$DESKTOP" "$ENCRYPT"
echo "screenshots: $D/*.png"

#!/usr/bin/env bash
# Boot the newest ISO in QEMU/KVM with UEFI firmware and a disposable disk.
# Never touches host disks: the only disk is build/vm/disk.qcow2.
# BOOT=disk boots the installed system from that disk without the ISO.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $EUID -ne 0 ]] || { echo "run-vm: run as your user, not root (root has no access to your display)" >&2; exit 1; }
media=()
if [[ ${BOOT:-iso} != disk ]]; then
    iso=$(ls -t out/*.iso 2>/dev/null | head -1)
    [[ -n $iso ]] || { echo "run-vm: no ISO in out/, run 'sudo make iso'" >&2; exit 1; }
    # bootindex, not -boot d: OVMF puts it first in its boot order on every start,
    # even when vars.fd still holds a boot entry from an earlier install.
    media=(-drive "file=$iso,if=none,id=cd,media=cdrom,readonly=on" -device ide-cd,drive=cd,bus=ide.0,bootindex=0)
fi
code=/usr/share/edk2/x64/OVMF_CODE.4m.fd
vars=/usr/share/edk2/x64/OVMF_VARS.4m.fd
[[ -r $code ]] || { echo "run-vm: OVMF not found at $code (pacman -S edk2-ovmf)" >&2; exit 1; }
mkdir -p build/vm
disk=build/vm/disk.qcow2
# An empty disk boots to "Boot0009 ... Not Found" and PXE, which looks like a
# bootloader bug. An installed disk is gigabytes; a new one is a few hundred KiB.
if [[ ${BOOT:-iso} == disk ]] && [[ ! -f $disk || $(stat -c %s "$disk") -lt 1048576 ]]; then
    echo "run-vm: $disk has no installed system; run 'make run' and install to it first" >&2
    exit 1
fi
if [[ ! -f $disk ]]; then
    qemu-img create -f qcow2 "$disk" 32G >/dev/null
    # A new disk gets new firmware variables: old boot entries name partitions that no longer exist.
    cp "$vars" build/vm/vars.fd
fi
[[ -f build/vm/vars.fd ]] || cp "$vars" build/vm/vars.fd
exec qemu-system-x86_64 \
  -enable-kvm -machine q35 -cpu host -smp 4 -m 4G \
  -drive if=pflash,format=raw,readonly=on,file="$code" \
  -drive if=pflash,format=raw,file=build/vm/vars.fd \
  -drive "file=$disk,if=none,id=hd,format=qcow2" -device virtio-blk-pci,drive=hd,bootindex=1 \
  "${media[@]}" \
  -device virtio-vga-gl -display gtk,gl=on \
  -nic user,model=virtio-net-pci \
  "$@"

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
    media=(-cdrom "$iso" -boot d)
fi
code=/usr/share/edk2/x64/OVMF_CODE.4m.fd
vars=/usr/share/edk2/x64/OVMF_VARS.4m.fd
[[ -r $code ]] || { echo "run-vm: OVMF not found at $code (pacman -S edk2-ovmf)" >&2; exit 1; }
mkdir -p build/vm
[[ -f build/vm/vars.fd ]] || cp "$vars" build/vm/vars.fd
[[ -f build/vm/disk.qcow2 ]] || qemu-img create -f qcow2 build/vm/disk.qcow2 32G >/dev/null
exec qemu-system-x86_64 \
  -enable-kvm -machine q35 -cpu host -smp 4 -m 4G \
  -drive if=pflash,format=raw,readonly=on,file="$code" \
  -drive if=pflash,format=raw,file=build/vm/vars.fd \
  -drive file=build/vm/disk.qcow2,if=virtio,format=qcow2 \
  "${media[@]}" \
  -device virtio-vga-gl -display gtk,gl=on \
  -nic user,model=virtio-net-pci \
  "$@"

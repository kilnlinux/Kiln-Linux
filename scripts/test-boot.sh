#!/usr/bin/env bash
# Boot the newest ISO offline. No writable disks, saved firmware, or host display.
set -euo pipefail
cd "$(dirname "$0")/.."
iso=
for file in out/*.iso; do
    if [[ -f $file && ( -z $iso || $file -nt $iso ) ]]; then iso=$file; fi
done
[[ -n $iso ]] || { echo 'No ISO in out/' >&2; exit 1; }
for tool in socat tesseract qemu-system-x86_64; do command -v "$tool" >/dev/null || { echo "Missing $tool" >&2; exit 1; }; done
echo "Testing $iso"
boot() (
    work=$(mktemp -d)
    pid=
    trap 'if [[ -n ${pid:-} ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" || true; fi; rm -rf "$work"' EXIT
    firmware=()
    if [[ $1 == UEFI ]]; then
        firmware=(-bios /usr/share/edk2/x64/OVMF.4m.fd)
    fi
    qemu-system-x86_64 -enable-kvm -cpu host -machine q35 -smp 4 -m 4G \
        "${firmware[@]}" -cdrom "$iso" -boot d -nic none -device virtio-vga \
        -display none -no-reboot -monitor unix:"$work/monitor",server,nowait &
    pid=$!
    for ((attempt=0; attempt<30; attempt++)); do
        sleep 3
        kill -0 "$pid"
        echo "screendump $work/screen.ppm" | socat -t 1 - UNIX-CONNECT:"$work/monitor" >/dev/null
        screen=$(tesseract "$work/screen.ppm" stdout --psm 11 2>/dev/null)
        if grep -qi 'Welcome to Kiln' <<<"$screen"; then
            echo "$1: Kiln Welcome visible"
            exit 0
        fi
    done
    printf '%s: timed out waiting for Kiln Welcome. Last screen:\n%s\n' "$1" "$screen" >&2
    exit 1
)
boot UEFI
boot BIOS

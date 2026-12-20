# Kiln Linux (working name)

Arch Linux, preassembled: a KDE Plasma desktop, and a module system
that adds or removes whole features (gaming, printing, containers, ...) with a
preview and without ever touching packages you installed yourself.

Name and colors live in `branding/branding.env`. The CLI is `distroctl` for now.

## Status

Live ISO with a graphical installer (Calamares), module CLI. See `PROGRESS.md`.

## Build (on Arch or an Arch-based host)

    make doctor          # check tools: go, archiso, qemu, edk2-ovmf
    make build test      # bin/distroctl, unit tests
    sudo make packages   # build packages/* in a clean chroot -> repo/ (ONLY=name for one)
    scripts/sync-linux-kiln.sh   # refresh linux-kiln from Arch's kernel package
    sudo make iso        # out/kiln-YYYY.MM.DD-x86_64.iso + SHA256SUMS
    make run             # boot it in QEMU/KVM (UEFI, disposable 32G qcow2)
    make run-disk        # boot what the installer put on that disk

Building on a non-Arch host (e.g. Void): run the same commands inside an Arch
VM or `systemd-nspawn`/chroot made with the Arch bootstrap tarball. The build
touches only `build/`, `out/` and `bin/` in this repo.

## distroctl

    distroctl info
    distroctl module list | show <id> | status
    distroctl --dry-run module enable gaming
    distroctl app list | install <id> | remove <id>
    distroctl kernel list | install linux-lts | remove <k>
    distroctl update check | apply
    sudo distroctl module enable gaming
    sudo distroctl module disable gaming

`--json` for scripts, `--yes` to skip the prompt. Exit codes: 0 ok, 1 error,
2 usage, 3 refused (conflict, dependency, not root, declined).

Rules the module planner enforces (tested in `internal/modules`):
- A package already installed when a module is enabled is never removed by it.
- A package needed by another enabled module is never removed.
- Protected core packages (`modules.Protected`) are never removed.
- Disabling a module another enabled module depends on is refused.
- Installing always runs `pacman -Syu` (no partial upgrades).

Module definitions: `modules/*.toml` (installed to `/usr/share/kiln/modules`).
State: `/var/lib/kiln/modules.json`.

## Layout

    archiso/     live ISO profile; installer config in airootfs/etc/calamares
    apps/        Kiln Welcome and Kiln Hub (Qt6/QML + C++), packaged as kiln-apps
    apps.toml    curated app list for Kiln Hub
    packages/    PKGBUILDs we build (calamares, kiln-apps) (derived from archiso releng; @PLACEHOLDERS@ rendered at build)
    branding/    name, ids, colors
    cmd/         distroctl entry point
    internal/    modules (pure planner), system (pacman/systemctl/proc wrappers)
    modules/     module definitions
    scripts/     build-iso.sh, run-vm.sh

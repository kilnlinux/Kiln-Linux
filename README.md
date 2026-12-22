<div align="center">

<img src="branding/logo/kiln.svg" width="112" alt="Kiln logo: an orange planet with a red crescent and a small moon">

# Kiln Linux

**Your system. Your way. Without the maintenance burden.**

An Arch Linux distribution with KDE Plasma, a Mars-themed desktop, and a module
system that adds or removes whole features in one step, and tells you exactly
what it will change first.

Release: **Mars** · rolling · x86-64 · [MIT](LICENSE)

</div>

> [!WARNING]
> **Pre-alpha.** The live ISO builds, boots and installs to disk in a VM. It has
> not been installed on real hardware yet. Do not install Kiln on a machine you depend on.
> See [What works today](#what-works-today).

---

## Why Kiln

Arch gives you everything and asks you to assemble it. Kiln does the assembly
and stays out of your way afterwards. It is still Arch underneath: the same
repositories, the same `pacman`, the same wiki.

- **Modules, not package lists.** Gaming, printing, containers, virtualization and
  more are *modules*: their packages, services and settings as one unit. Turn one
  on and Kiln shows what it will install, how much space it takes and which
  services start, before it asks for your password. Turn it off and only what the
  module added goes away. Packages you installed yourself are never touched.
- **Kiln Hub.** One app for apps, modules, kernels and updates, built with KDE's
  Kirigami so it feels like part of Plasma. Every action goes through `kilnctl`,
  so the GUI and the command line always agree.
- **A desktop that looks finished.** Plasma 6 on Wayland with Kiln's own colour
  scheme, login screen, window style, terminal colours and wallpapers, all from
  one palette.
- **Guard rails where Arch has none.** Kiln refuses to remove the kernel you are
  running or your last kernel, warns when you have no fallback kernel, and never
  does partial upgrades.
- **A way back from a bad update.** On Btrfs, the installer's default, Kiln
  snapshots the system before and after every package change and lists the
  snapshots in the boot menu. See [Recover from a bad update](#recover-from-a-bad-update).
- **Power profiles.** Power Saver, Balanced and Performance through
  power-profiles-daemon, switchable from Plasma's battery applet or with
  `kilnctl profile set`, or in Kiln Hub.
- **Few, documented defaults.** Swap settings that suit compressed memory,
  systemd-oomd, file search by name only, and a weekly mirror refresh. All plain,
  commented files in `/etc`, with no custom daemon. Effect not measured yet: see
  [PROGRESS.md](PROGRESS.md#performance-numbers).
- **No telemetry.** Nothing phones home. The installer makes one request to KDE's
  GeoIP service to suggest your time zone, and you can turn that off.
  Installed systems fetch Arch's public mirror status once a week (`reflector.timer`).

## What works today

Honest status, updated with every change. Details are in [PROGRESS.md](PROGRESS.md).

| | Status |
|---|---|
| Live ISO (Plasma 6, Wayland) | ✅ Builds and boots in QEMU |
| `kilnctl` CLI and module planner | ✅ Unit-tested; dry runs checked against a real pacman database |
| Kiln Hub, Kiln Welcome | ✅ Run on the live ISO |
| Mars theme: colours, login screen, wallpapers | ✅ Seen on the live ISO |
| Power profiles (`kilnctl profile`) | 🚧 Tested on a dev machine, not yet on the ISO |
| Graphical installer (Calamares) | ✅ Installs to disk in QEMU (UEFI), last passed 2026-12-21; boots to Plasma with no live-session user left behind. Not yet on real hardware, BIOS or LUKS |
| Extra desktops in the installer (GNOME, Xfce, COSMIC, Hyprland, …) | ⏸️ Frozen: installer offers Plasma only. The Plasma install now passes; unfreezing is pending |
| `linux-kiln` performance kernel | 🚧 Optional; needs the Kiln repository |
| Signed `[kiln]` package repository and update notifications | 🚧 Built and tested locally; not published yet |
| Btrfs snapshots, boot-to-snapshot recovery | 🚧 Snapshot, boot, restore and update again work in QEMU (UEFI) on a scripted install; not yet run through the graphical installer, with LUKS, BIOS or on real hardware |
| `kilnctl update` | 🚧 Real kernel upgrade tested in the same VM; not yet from Kiln Hub |

Known limitations are listed in [KNOWN_ISSUES.md](KNOWN_ISSUES.md).

## Modules

| Module | What it adds |
|---|---|
| `bluetooth` | Bluetooth stack and tools |
| `development` | Compilers, build tools and git |
| `docker` | Docker engine (rootful daemon) |
| `flatpak` | Flatpak runtime for sandboxed apps |
| `gaming` | Steam, GameMode (tunes for performance while a game runs), MangoHud, Gamescope, the LAVD CPU scheduler, NTSync (needs `[multilib]`) |
| `podman` | Rootless containers |
| `printing` | CUPS and printer discovery |
| `scanning` | SANE scanner drivers and a scanning app |
| `virtualization` | QEMU/KVM with libvirt and virt-manager |

A module is a small TOML file in [`modules/`](modules). The planner resolves the
dependencies between modules, refuses conflicts, and keeps track of which packages
each module owns.

## kilnctl

```console
$ kilnctl --dry-run module enable gaming   # preview: packages, size, services
$ sudo kilnctl module enable gaming
$ kilnctl module list
$ kilnctl app install obs                  # curated apps
$ kilnctl kernel install linux-lts         # add a fallback kernel
$ kilnctl update check                     # pending updates, no root needed
$ sudo kilnctl update                      # preview, upgrade, check the kernels
$ kilnctl profile list                     # powersave, balanced, performance
$ kilnctl profile set performance          # no root needed
$ kilnctl performance                      # kernel, zram, CPU scheduler, oomd (read-only)
```

`--json` gives machine-readable output, `--yes` skips the confirmation prompt.
Exit codes: `0` ok, `1` error, `2` usage, `3` refused (conflict, dependency,
not root, declined).

`kilnctl update` shows what will change, runs a full `pacman -Syu`, then checks
that every installed kernel has a matching image and initramfs in `/boot` and
tells you if a restart is needed. If something is wrong it says so and exits
with `1`, before you restart into it.

## Recover from a bad update

This needs a Btrfs install (the installer's default); ext4 has no snapshots.
Kiln takes a snapshot before and after every pacman transaction, plus hourly
and daily ones. Old ones are deleted automatically, sooner when less than 20%
of the disk is free.

1. **Boot a snapshot.** Restart, choose **Kiln Linux snapshots** at the bottom
   of the boot menu, then one marked `pre` from before the update, then a kernel.
   You get a working system, but changes outside `/home` are lost at the next
   restart, so `kilnctl` refuses to make any. Try another snapshot if the
   problem is still there.
2. **Restore it.** Open **Btrfs Assistant**, go to the Snapper tab, then
   Browse/Restore, select the same snapshot and restore it. Without a desktop,
   log in on a text console (Ctrl+Alt+F3):

   ```sh
   sudo btrfs-assistant -l     # list; the first number on each line is the index
   sudo btrfs-assistant -r 3   # restore index 3
   ```
3. **Restart** and boot normally.

The restore covers the system: packages, kernels, `/etc`, and everything else
under `/var` and `/opt`, including databases, containers and virtual machine
disks. It does not touch `/home`, logs or the package cache. The replaced system
is kept as a subvolume named `@_backup_<date>`; delete it in Btrfs Assistant
once you are happy, as it takes up space.

Do not use `snapper rollback`: it fails inside a booted snapshot, and Kiln boots
the subvolume `@` by name, not the default subvolume that command changes.

If no snapshot boots, do the same by hand from the live ISO (`lsblk -f` shows
which partition is Btrfs; unlock it first if it is encrypted):

```sh
sudo mount -o subvolid=5 /dev/sdXN /mnt
sudo grep -H '<date>\|<description>' /mnt/@snapshots/*/info.xml   # pick a number
sudo mv /mnt/@ /mnt/@broken
sudo btrfs subvolume snapshot /mnt/@snapshots/NUMBER/snapshot /mnt/@
sudo umount /mnt
```

Snapshots live on the same disk. They are not a backup.

## Build it

You need an Arch or Arch-based host. The build only writes to `build/`, `out/`,
`bin/` and `repo/` inside this repository. The kernel and the two apps
live in their own repositories, included here as submodules:
[kiln-kernel](https://github.com/kilnlinux/kiln-kernel),
[control-hub](https://github.com/kilnlinux/control-hub) (Kiln Hub) and
[Kiln-Welcome](https://github.com/kilnlinux/Kiln-Welcome). Clone with:

```sh
git clone --recursive https://github.com/kilnlinux/Kiln-Linux.git
```

An existing clone gets them with `git submodule update --init`.

```sh
make doctor          # check for go, archiso, qemu, edk2-ovmf, rsvg-convert
make build test      # build kilnctl and run the unit tests
sudo make packages   # build packages/* in a clean chroot into repo/ (ONLY=name for one)
sudo make iso        # out/kiln-YYYY.MM.DD-x86_64.iso and SHA256SUMS
make run             # boot the ISO in QEMU/KVM (UEFI, disposable 32 GB disk)
make run-disk        # boot whatever the installer put on that disk
```

### Updates for users: the `[kiln]` repository

Kiln's own packages (the kernel, `kilnctl`, Kiln Hub, Kiln Welcome, the
installer) reach installed systems through a signed pacman repository hosted on
this repository's GitHub releases. Users get them with every normal
`pacman -Syu` or from Kiln Hub, and a daily notification tells them when
updates are waiting. Nothing installs itself unattended.

```sh
make keygen          # once: create the signing key (asks for a passphrase); back it up
sudo make packages   # build
make publish         # sign packages and database, upload to the [kiln] repository
```

The private key never leaves your machine. To update the kernel, see
[kiln-kernel](https://github.com/kilnlinux/kiln-kernel#maintaining-it).

## Change the name or colours

Name, release codename, colours and URLs all live in one file,
[`branding/branding.env`](branding/branding.env). The build fills them into
every file that needs them, from `os-release` to the installer.

## Repository layout

```
apps/        Kiln Hub (control-hub) and Kiln Welcome (submodules), update notifier
archiso/     live ISO profile, installer configuration
branding/    logo, wallpapers, Plasma and login screen themes, branding.env
cmd/         kilnctl
internal/    module planner, kernels, apps, system helpers (Go)
modules/     module definitions (TOML)
packages/    PKGBUILDs: kiln-apps, kiln-keyring, calamares, colloid-icon-theme; linux-kiln (submodule)
scripts/     build helpers
```

The reasoning behind the bigger choices is in [DECISIONS.md](DECISIONS.md).

## Contributing

Kiln is early, and bug reports from real hardware are the most useful thing
right now. When you open an issue, include:

- what you did and what happened
- `kilnctl info` output, or your CPU, GPU and whether you used a VM
- for installer problems, `session.log` from `~/.cache/calamares/` (or `/root/.cache/calamares/`) on the live system

Changes should keep the project maintainable by one person: small, tested, and
documented in `PROGRESS.md` and, for decisions, `DECISIONS.md`.

## License

Kiln's own code, configuration and artwork are under the [MIT License](LICENSE).

Kiln builds on other people's work, which keeps its own licence:

- **Arch Linux** packages and repositories; the PKGBUILDs in `packages/` are
  derived from Arch and AUR packaging. `linux-kiln` is the Linux kernel (GPL-2.0).
- **Calamares** installer (GPL-3.0-or-later).
- **KDE Plasma**, **Kirigami** and **Breeze**, which Kiln themes but does not modify.
- **Mars globe** in Kiln Welcome: the Viking MDIM 2.1 colour mosaic by
  NASA / JPL / USGS (public domain), reduced to 4096×2048.
- **Sora** and **Instrument Sans** fonts in the boot menu (GRUB) theme, under the
  SIL Open Font License (licence texts in `branding/sddm/kiln/fonts/`).

Kiln Linux is not affiliated with or endorsed by Arch Linux or KDE.

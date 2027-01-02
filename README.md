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

## Download

[Mars Alpha 2](https://github.com/kilnlinux/Kiln-Linux/releases/tag/mars-alpha-2)
is for testing in UEFI virtual machines. The ISO is split in two because GitHub
limits release files to 2 GiB; the release notes show how to join and verify it.

## Why Kiln

Arch gives you everything and asks you to assemble it. Kiln does the assembly
and stays out of your way afterwards. It is still Arch underneath: the same
repositories, the same `pacman`, the same wiki.

- **Modules, not package lists.** Gaming, printing, containers, virtualization and
  more are *modules*: their packages, services and settings as one unit. Turn one
  on and Kiln shows what it will install, how much space it takes and which
  services start, before it asks for your password. Turn it off and only what the
  module added goes away. Packages you installed yourself are never touched.
- **Kiln Hub.** One app for apps, modules, kernels and updates, in Kiln's own
  Mars look, the same on every desktop. Every action goes through `kilnctl`,
  so the GUI and the command line always agree.
- **A desktop that looks finished.** Plasma 6 on Wayland with Kiln's own colour
  scheme, login screen, window style, terminal colours and wallpapers, all from
  one palette.
- **Guard rails where Arch has none.** Kiln refuses to remove the kernel you are
  running or your last kernel, warns when you have no fallback kernel, and never
  does partial upgrades.
- **Power profiles.** Power Saver, Balanced and Performance through
  power-profiles-daemon, switchable from Plasma's battery applet or with
  `kilnctl profile set`. Standard kernel interfaces, no hidden tuning.
- **No telemetry.** Nothing phones home. The installer makes one request to KDE's
  GeoIP service to suggest your time zone, and you can turn that off.

## What works today

Honest status, updated with every change. Details are in [PROGRESS.md](PROGRESS.md).

| | Status |
|---|---|
| Live ISO (Plasma 6, Wayland) | ✅ Boots offline to Kiln Welcome in QEMU with UEFI and BIOS (Mars Alpha 2, January 1 ISO) |
| `kilnctl` CLI and module planner | ✅ Unit-tested; dry runs checked against a real pacman database |
| Kiln Hub, Kiln Welcome | ✅ Run on the live ISO |
| Mars theme: colours, login screen, wallpapers | ✅ Seen on the live ISO |
| Power profiles (`kilnctl profile`) | 🚧 Included in Mars Alpha 2; switching tested only on a dev machine |
| Graphical installer (Calamares) | ✅ Installs to disk in QEMU (UEFI); reboot, login and `pacman -Syu` work. Not yet on real hardware, BIOS or LUKS |
| `linux-kiln` performance kernel | 🚧 Optional; needs the Kiln repository |
| Signed `[kiln]` package repository and update notifications | 🚧 Published; `pacman -Syu` from it works in QEMU. Update notifications not yet verified on an installed system |
| Btrfs root snapshots | Experimental. Use ext4 for Alpha 2. See [known issues](KNOWN_ISSUES.md). |

Known limitations are listed in [KNOWN_ISSUES.md](KNOWN_ISSUES.md).

## Upgrade snapshots

Guided Alpha 2 installs use ext4 and have no automatic snapshots. Avoid manual Btrfs installs until the boot and home mount issues are fixed.

Experimental Btrfs installs take one root snapshot before any pacman transaction that upgrades packages. If snapshot creation fails, pacman stops before changing packages. Run `sudo snapper -c root list` to inspect snapshots. The cleanup timer trims ordinary numbered snapshots to five. Separate subvolumes such as `/home` are excluded. Keep independent backups.

## Modules

| Module | What it adds |
|---|---|
| `bluetooth` | Bluetooth stack and tools |
| `development` | Compilers, build tools and git |
| `docker` | Docker engine (rootful daemon) |
| `flatpak` | Flatpak runtime for sandboxed apps |
| `gaming` | Steam, GameMode (tunes for performance while a game runs), MangoHud, Gamescope (needs `[multilib]`) |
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
$ kilnctl doctor                          # read-only diagnostics
$ kilnctl update history                  # last 100 package changes
$ kilnctl update check
$ kilnctl profile list                     # powersave, balanced, performance
$ kilnctl profile set performance          # no root needed
```

`--json` gives machine-readable output, `--yes` skips the confirmation prompt.
Exit codes: `0` ok, `1` error, `2` usage, `3` refused (conflict, dependency,
not root, declined).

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
make test-boot       # offline UEFI and BIOS smoke tests (KVM, OVMF, socat, Tesseract English)
make run             # boot the ISO in QEMU/KVM (UEFI, disposable 32 GB disk)
make run-disk        # boot whatever the installer put on that disk
```

### Checking an installation

Kiln Hub’s **System health** runs `kilnctl doctor`. It reports pacman database
errors, failed services, fstab problems and missing or empty kernel and initramfs
files. Live sessions skip boot file checks. `kilnctl update apply` repeats the
boot file check after an upgrade. A failed check leaves the upgrade installed.
Repair missing files before restarting.

New installs enable [multilib]. After an offline install, run a full update
before previewing Gaming. Module estimates include dependencies using the local
sync databases. They exclude unrelated upgrades and can change after refresh.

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
packages/    PKGBUILDs: kiln-apps, kiln-keyring, calamares; linux-kiln (submodule)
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

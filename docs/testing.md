# Testing

## Automated: `make test`

No root, no VM, under a minute. CI (`.github/workflows/ci.yml`) runs it in an
`archlinux:base-devel` container on every push and pull request; on a `v*`
tag it also attaches `kiln-updates-*.pkg.tar.zst` to the GitHub release so
`kiln-update` can update it. The ISO is still built and uploaded by hand.


- twmx updater wrapper: configuration seeding and preservation, delegation to
  the updated upstream helper, error propagation and root refusal;
- installer failure handling with mocked commands: every failed stage stops
  immediately, without touching disks; download recovery checks bounded retries,
  fallback mirrors, full database refreshes, preserved mirror lists and fatal
  signature errors;
- kiln unit tests (manifest validation, planning rules, CLI parsing, state
  file round trip) and integration tests (the real binary against a fake
  `pacman` on `PATH`: plan buckets, unknown packages, idempotent apply, root
  check, purge planning, export, doctor);
- `cargo clippy -D warnings`;
- `bash -n` on every script, and shellcheck if installed;
- every package name in `profiles/` and `packages.x86_64` exists in the
  repositories.

## Manual: real pacman, no root

archiso's rootless mode makes this possible: `pacstrap -N` installs into a
directory inside a user namespace, and `arch-chroot -N` enters it. The
commands, as run on 2026-11-03:

```sh
R=/tmp/kiln-root; mkdir -p $R
pacstrap -N $R base
unshare --map-auto --map-root-user -- sh -c "
  install -Dm755 packages/kiln/target/release/kiln $R/usr/local/bin/kiln
  mkdir -p $R/usr/share/kiln && cp -r profiles $R/usr/share/kiln/"
arch-chroot -N $R pacman -S --noconfirm foot     # a "manually installed" package
arch-chroot -N $R kiln apply core --yes
arch-chroot -N $R kiln apply desktop --yes
arch-chroot -N $R kiln apply desktop             # second run
arch-chroot -N $R kiln remove desktop --purge --yes
arch-chroot -N $R kiln doctor
```

Results:

- `apply core`, `apply desktop`: pacman installed the missing packages and
  state recorded only those; `foot` (already installed) was not recorded.
- second `apply desktop`: "satisfied, nothing to do", no pacman call.
- `remove desktop --purge`: removed the 6 kiln-installed packages and 59
  dependencies; **`foot` stayed installed**; core stayed active.
- `doctor`: all checks ok.
- Configs, checked with the real tools: `sway -C` (headless backend),
  `foot --check-config`, `fuzzel --check-config`: all pass. twmx with
  Kiln's `config.h` and `.Xresources` checked in Xvfb (screenshot). (`sway -C`
  does fail on a deliberately broken config, so the pass means something.)

## ISO build

`make iso` on 2026-11-03 (archiso 92, rootless): success, no mkinitcpio
errors, `out/kilnlinux-2026.11.03-x86_64.iso`, 1.1 GiB (squashfs 912 MiB).
Inspected without booting (`xorriso`, `unsquashfs`): BIOS and UEFI El Torito
images present, UEFI menu titled "Kiln Linux live medium", `/usr/lib/os-release`
is Kiln's (applied by the pacman hook during the build), root shell is bash,
`kiln`, `kiln-install`, profiles and skel configs are in place.

## QEMU, end to end: `make e2e`

`tests/qemu/run.sh` boots the newest ISO in QEMU (KVM), edits the boot entry
with simulated keypresses to add `script=http://10.0.2.2:8000/test.sh`, and
the live system runs `kiln-install --config` with `tests/qemu/install.cfg`
(erase `/dev/vda`, ext4). It then boots the installed disk and takes
screenshots. Desktops started from tty1 (twmx, i3, sway, Hyprland) get logged
in, open their terminal with Super+Return and run `kiln list`; the run fails
unless that terminal reports to serial that `kiln list` worked and the window
manager and its bar are running. The others show their login manager,
checked only by screenshot. Choose the combination with environment variables:

```sh
make e2e                                             # twmx, UEFI, systemd-boot
DESKTOP=gnome make e2e                               # any key of DESKTOPS in kiln-install
FIRMWARE=bios BOOTLOADER=limine make e2e             # BIOS: grub (default) or limine
ENCRYPT=yes make e2e                                 # LUKS2 root; the test types the passphrase at boot
FS=btrfs KERNEL=linux-lts make e2e                   # btrfs root, another kernel
```

Output lands in `build/e2e/<desktop>-<firmware>-<bootloader>/`, with `-<fs>`,
`-luks` and `-<kernel>` added when they aren't the defaults.

Run on 2026-11-03:

- ISO boots on UEFI (systemd-boot menu) and BIOS (syslinux menu) to the
  Kiln motd with root auto-login.
- Unattended install: every step ran, all 10 validation checks passed
  (kernel, initramfs, systemd-boot, fallback loader, root UUID in the boot
  entry and fstab, /boot in fstab, user, os-release, `kiln doctor`).
- Installed system: boots through systemd-boot, user login works, fastfetch
  shows the Kiln logo and `OS: Kiln Linux`, `kiln list` shows core and twmx,
  `systemctl --failed` is empty, `startx` starts twmx and Super+Return opens
  the themed xterm.

Run on 2026-11-05, with `make e2e` in each combination below: install,
validation, boot and tty1 login all passed.

- twmx, BIOS, GRUB and twmx, BIOS, Limine: twmx starts, xterm runs `kiln list`.
  Before this, both failed at `grub-install`/`limine bios-install` because
  the installer wrote the wrong GPT type GUID for the BIOS boot partition
  (v0.1.0 cannot install on BIOS).
- twmx, UEFI, Limine and twmx, UEFI, GRUB: same result.
- i3, UEFI, systemd-boot: i3 starts with the Kiln Graphite bar.

Run on 2026-11-06, same checks:

- twmx, UEFI, systemd-boot, LUKS2 and twmx, BIOS, GRUB, LUKS2: the initramfs
  asks `Please enter passphrase for disk kilnroot`, the typed passphrase
  unlocks root, twmx starts.
- twmx, UEFI, systemd-boot, btrfs root, `linux-lts` as the only kernel: twmx starts.

Run on 2026-11-07, with the serial check (terminal, `kiln list`, window
manager and bar running): twmx, sway and Hyprland on UEFI, systemd-boot all
pass. sway and Hyprland run under QEMU's `-vga std` with no GPU. The first
Hyprland run had no bar: waybar's volume module exits waybar when wireplumber
is missing, and audio was only an optional extra. The hyprland profile now
installs PipeWire and wireplumber.

Then, on the ISO rebuilt with that change: twmx and i3 (UEFI, systemd-boot),
twmx on BIOS with Limine and LUKS2, and twmx with `linux-zen` as the only
kernel all pass. The last two also reinstall `filesystem` in the installed
system and check that `/usr/lib/os-release` still says `ID=kiln`; it does.

Run on 2026-11-08, on the 2026.11.07 ISO: XFCE, Plasma and GNOME (UEFI,
systemd-boot) install, validate and boot to their login manager (LightDM,
SDDM with the Plasma (Wayland) session, GDM). Checked by screenshot only; the
test does not log in. GDM shows the Arch logo, not Kiln's.

Run on 2026-12-04/05, on the v0.2.0 ISO (kilnlinux-2026.12.04): XFCE, the
default since 0.2.0, with the test logging in at LightDM, writing `free -m`
and `zramctl` to serial from a terminal, and opening the Control Center
(`boot-center.png`). All four passed; memory in use on the idle desktop with
a terminal open, 3 GiB VM, zram0 1.4 GiB zstd as swap in each:

| Firmware, boot loader | Root | Used |
|---|---|---|
| UEFI, systemd-boot | ext4 | 504 MiB |
| BIOS, GRUB | ext4 | 497 MiB |
| UEFI, systemd-boot | ext4 in LUKS2 (passphrase typed at boot) | 499 MiB |
| UEFI, systemd-boot | btrfs | 511 MiB |

Old-laptop size, 2026-12-05 (`E2E_MEM=2G E2E_SMP=2 DESKTOP=xfce make e2e`,
v0.2.0 ISO, UEFI, ext4): the same checks pass with 2 GiB of RAM and 2 CPUs.
491 MiB in use, 1460 MiB available, zram0 976 MiB and unused. `systemd-analyze`:
3.0 s to graphical.target (277 ms kernel, 1.2 s initrd, 1.6 s userspace;
firmware and boot loader not included). The VM disk is a qcow2 file on an
NVMe SSD; a laptop with a hard disk will boot slower.

With Firefox, same VM (`E2E_HEAVY=1`, which also installs the apps extra):
a minute after opening en.wikipedia.org/wiki/Linux, 1106 MiB in use, 845 MiB
available, 1 MiB in zram swap. Firefox with one large page costs about
600 MiB on top of the desktop.

Earlier, a manual install on a VM caught a real bug: the installer wrote a
boot entry for a fallback initramfs that current Arch no longer builds.
Validation refused to report success; the entry is gone now.

Later, a user installed through the interactive dialog menus on a VM (ext4,
twmx): the install finished, the system booted and login worked. That run
showed kernel messages drawing over the progress box (now suppressed) and
no desktop on login. After the installer gained the tty1 autostart lines, a
reinstall from the rebuilt ISO confirmed that logging in on tty1 starts twmx.

The manual disk path also works: partitioning a VM disk in cfdisk (GPT, 1 GiB
EFI System, the rest Linux filesystem), then picking the EFI and root
partitions in the installer.

Real hardware: the live ISO booted from a USB stick on a real PC on
2026-11-08. By 2026-11-28 a user had installed Kiln on real hardware from
the ISO and reported that the installed system works. The machine and the
options chosen were not recorded.

## Not yet tested

- [ ] a root password
- [ ] Kiln Graphite configs for sway and Hyprland: started in `make e2e`
      on 2026-11-07, not reviewed beyond the bar and terminal. twmx + polybar ran in Xephyr from the real `.xinitrc` on 2026-11-03:
      bar, workspaces, title, volume, clock, borders and xterm colors show; Wi-Fi and
      battery modules hide on a machine without them; on installed systems since 2026-11-05 (above)
- [ ] `linux-hardened`, and several kernels at once (one boot entry
      each; dry-run only). `linux-lts` and `linux-zen` alone pass `make e2e`
- [ ] logging in to XFCE, Plasma and GNOME: `make e2e` on 2026-11-08 only
      checks that their login manager appears
- [ ] installer failure path under real faults (e.g. pull the network during
      pacstrap); `tests/installer.py` covers each stage failing with mocked commands

## Resource use

Measured (pacman's "Installed Size", summed, in the rootless chroot above,
which has no kernel or firmware):

| Set | Size | Packages |
|---|---|---|
| base + core | 731 MiB | 178 |
| base + core + desktop | 1094 MiB | 243 |

An installed system adds `linux` (162 MiB), `linux-firmware` (418 MiB
across its split packages), microcode and initramfs images on the ESP.
Firmware is the biggest single item, and is kept: without it, most Wi-Fi and
GPUs don't work.

Idle RAM (QEMU, 3 GiB): the XFCE default uses 497 to 511 MiB with a
terminal open (see the v0.2.0 table above). A twmx install, logged in on the
TTY 55 s after boot, before startx: 290 MiB used, as fastfetch reports it.
Boot time: 3.0 s from kernel to graphical.target in the 2 GiB VM above, on
an SSD. Not measured on real hardware yet. To measure on an installed system, after boot
and login, idle for a minute:

```sh
free -m                          # "used" column
systemd-analyze                  # kernel + userspace boot time
systemd-analyze blame | head     # slowest units
systemctl list-units --type=service --state=running
```

Expected running services on Core: systemd's own (journald, udevd, logind,
timesyncd, enabled by the installer), dbus-broker, NetworkManager, wpa_supplicant (when Wi-Fi is
used), getty. Nothing from Kiln runs in the background: `kiln` only runs
when you call it.

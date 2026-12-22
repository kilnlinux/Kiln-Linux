# Progress

## Done (2026-12-20)
- archiso profile: KDE Plasma 6 Wayland (SDDM autologin), Konsole, Dolphin, Kate,
  Firefox, PipeWire, NetworkManager, Mesa/Vulkan. (Hyprland + Quickshell dropped
  2026-12-20.)
- `kilnctl`: info, module list/show/status/enable/disable, --dry-run, --json, --yes.
- 10 module definitions; package names checked against Arch repos on 2026-12-20.
- Build: `make build test iso run`.

## Verified
- `go vet`, `go test` pass (planner: dep order, conflicts both ways, ownership,
  protected packages, refusal when depended on, cycle and typo detection,
  shipped definitions load).
- kilnctl dry-runs against a real pacman database (CachyOS host).
- profiledef.sh sources; placeholder rendering produces no leftover @TOKENS@.

## Installer (2026-12-20, not yet built)
- Calamares from local repo; offline unpackfs install; Btrfs/ext4; LUKS; GRUB
  (UEFI, BIOS fallback); os-prober for dual boot; SDDM login; zram.
- Install test procedure: `make run`, run installer on the virtio disk, then
  `make run-disk`. Check: SDDM login, Plasma starts, keyboard layout applied, `sudo` works,
  `passwd -S root` shows L, no `live` user, `pacman -Syu` works (keyring).

## Apps (2026-12-20)
- kilnctl `app`, `kernel`, `update` commands; unit tests for kernel mapping and
  removal rules, app list loading.
- kiln-welcome and kiln-hub compile against Qt 6.12; loaded offscreen with real
  kilnctl data and screenshotted (default Qt style; Plasma will use Breeze).
- Not verified: pkexec/polkit flow, kernel install + GRUB regeneration,
  package build in the chroot.
- Missing vs CachyOS: background update notifier (cachy-update), Arch news
  before updating, AUR.

## Installer desktops (frozen 2026-12-21)
- Desktops page (netinstall) + packages step, untested. Frozen: both are
  commented out in calamares/settings.conf until a Plasma install passes end
  to end. Definitions and themes stay in the repo; unfreeze by uncommenting.
- 2026-12-21: the Plasma-only install passed (see Live ISO). Still frozen
  until the owner decides to unfreeze.

## Mars theme (2026-12-20)
- install-theme.sh dry-run into a scratch profile: all files placed, previews
  and the 640x480 boot splash correct. Not yet seen in a running Plasma/SDDM.

## KDE theme (2026-12-20)
- SDDM theme: loads in the real sddm-greeter-qt6 (--test-mode, offscreen) with
  no QML errors; screenshot via a mock harness looks right. Not yet used on a
  real login (password, session switch, power buttons untested).
- Konsole scheme/profile and window border config installed; not yet seen running.

## Kiln Hub redesign (2026-12-20)
- Builds; the binary loads its QML with no errors. Every page and the module
  plan dialog screenshotted with real kilnctl JSON through a mock runner.
  Real pkexec changes from the new UI untested.

## Live ISO (2026-12-20, owner's QEMU run)
- Builds and boots to Plasma; Kiln Hub runs with the Mars theme.
- Installer reached unpackfs and failed on missing microcode images; fixed in
  5821672.
- Next run failed at packages: `pacman -Sy` in the chroot had no mirrors and no
  DNS. Fixed with shellprocess@netsetup.
- 2026-12-21: full install in QEMU (UEFI) passed; reboot, SDDM login and
  `pacman -Syu` against core, extra and the published [kiln] work. That run
  predates the shellprocess@session step.
- 2026-12-21, kiln-test ISO (ec383bc), owner's QEMU run (UEFI): the next
  install had failed at shellprocess@session ("Missing variables are:
  n,n,f,f,s,s": Calamares expands $name in shellprocess commands); fixed by
  moving the logic to /usr/local/lib/installer/set-session. With that, the
  install passed and the installed system boots to Plasma. Checked by the
  owner: no `live` user (`getent passwd live` empty, /home has only the
  created user), `passwd -S root` shows L, Alacritty works, theme approved.
- Not reported on that run: keyboard layout, `sudo`, `pacman -Syu`, the
  SDDM default session file, the new logo in each place, Kiln Hub blur.

## Snapshots and kilnctl update (2026-12-21)
- Installer: @snapshots subvolume, snapper + snap-pac + grub-btrfs + Btrfs
  Assistant set up by `setup-snapshots`, grub-btrfs-overlayfs in the initramfs.
- `kilnctl update`: preview, pacman -Syu, kernel and initramfs check; unit-tested.
- Tested in a headless QEMU VM (UEFI). The 2026-12-21 ISO's squashfs plus the new
  packages and files, installed by a script that ran Calamares' own mount, fstab,
  initcpiocfg, grubcfg and bootloader modules, not the graphical installer:
  - linux 7.3.8 to 7.3.9 with `kilnctl --yes --json update apply`: snapshots
    before and after, reboot hint; a stale initramfs is reported (exit 1).
  - GRUB lists the snapshots; the one before the update boots to the login screen.
  - Btrfs Assistant's command line restores it from inside; normal boot is back on
    the old kernel, and updating again works. The by-hand commands work too.
  - Cleanup drops to the lower limits when free space is under FREE_LIMIT.
  - An ext4 install boots with the same initramfs hook and no failed units; packages
    install and remove normally, without snapshots.
- noatime was added to the Btrfs mount options after these runs; not booted yet.
- Not tested: an ISO built with these changes, the graphical installer, Btrfs
  Assistant's window, Kiln Hub's update button, LUKS, BIOS, real hardware.

## Performance defaults (2026-12-21, not yet on an ISO)
- /etc: zram sysctls, systemd-oomd (installed system only) with drop-ins, Baloo
  names only, reflector.timer (weekly, enabled by the installer). Gaming module:
  scx-scheds running scx_lavd, ntsync-autoload. `kilnctl performance`. Kiln Hub:
  power profile switch and status card on the Kernels page.
- Checked on a dev machine: unit files with systemd-analyze, the Baloo key with
  kreadconfig6, reflector with the shipped config, package names and files
  against Arch's repositories, Hub offscreen with a fake power-profiles-daemon.
- Not verified: any of it on an installed Kiln, an actual oomd kill, scx_lavd
  started by the module, NTSync in a game.

### Performance numbers
No improvement is claimed until this is filled in. Same VM settings for both
runs: `scripts/measure.sh`, 2 minutes after login, nothing else open.

| | Before (kiln-test, ec383bc) | After |
|---|---|---|
| Boot, userspace (systemd-analyze) | | |
| Memory used at idle (free -m) | | |
| zram data / compressed (zramctl) | | |
| pacman database refresh | | |
| pacman upgrade plan | | |

## Not verified
- Install on real hardware, BIOS boot, LUKS.
- Real (non-dry-run) module enable/disable, including from Kiln Hub via
  pkexec (test pending: enable then disable bluetooth on the installed VM).

## Known issues / limits
- A package shared by two modules stays installed after both are disabled
  (see `shortcut:` in internal/modules). Safe direction.
- Disk estimate excludes dependencies.
- gaming module needs [multilib]; failure is reported, not fixed.
- No Polkit backend yet: changes need sudo.

## Next
1. Real module enable/disable and `kilnctl profile set` on the installed VM; `make publish` so [kiln] matches the ISO.
2. Build an ISO with the snapshot setup and run it through the graphical installer; then LUKS.
3. Limine or GRUB (see DECISIONS.md); snapshots currently depend on GRUB.

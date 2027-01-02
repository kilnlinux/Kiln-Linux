# Progress

## 2026-12-24

- The December 23 ISO reached Kiln Welcome offline under UEFI and BIOS in QEMU. Run `make test-boot` to repeat.
- Source changes awaiting a rebuilt ISO include installer boot file checks, multilib, system health, package history, dependency estimates and checks after updates.
- Mocked publisher tests cover missing or changed digests and interrupted signature uploads.
- Shared package ownership transfer already has regression coverage in `TestSharedOwnershipUntilLastDisable`.

## 2026-12-25

- The December 25 ISO, with Calamares 3.4.3 and `linux-kiln` 7.3.11, reached Kiln Welcome offline under UEFI and BIOS in QEMU. Installation from it is untested.
- Removed the installer's Desktops page: Plasma only. Needs a rebuilt ISO.

## 2027-01-01

- Released Mars Alpha 2 (January 1 ISO). In QEMU: live boot with UEFI and BIOS; with UEFI, guided ext4 install, GRUB, login, `kilnctl doctor` and `pacman -Syu`.
- Published linux-kiln 7.3.11.arch1-2, kiln-apps 0.3.0-4 and Calamares 3.4.3-1 to `[kiln]`. An offline Alpha 1 install upgraded from it with `pacman -Syu` and rebooted into the new kernel.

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

## Installer desktops (2026-12-20, untested, removed 2026-12-25)
- Desktops page (netinstall) + packages step; test with and without network.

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
  `pacman -Syu` against core, extra and the published [kiln] work.

## Not verified
- Install on real hardware, BIOS installation, LUKS.
- Real (non-dry-run) module enable/disable.

## Known issues / limits
- Test real Hub changes through pkexec on an installed VM.
- Btrfs remains experimental. See KNOWN_ISSUES.md.

## Next
1. Rebuild the packages and ISO. Repeat the install, reboot, login and update tests.
2. Test module enable and disable, power profiles and failed upgrades in a disposable VM.
3. Verify Btrfs subvolume mounts and GRUB boot before enabling rollback.

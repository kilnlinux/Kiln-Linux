# Decisions

- **Live ISO derived from archiso `releng`** (copied, not overlaid): keeps the
  rescue toolset for recovery use; diff against `/usr/share/archiso/configs/releng`
  when archiso updates.
- **NetworkManager instead of releng's systemd-networkd + iwd**, so the live
  session and installed system use one stack (`nmtui` now, GUI later).
- **Live user via sysusers.d + tmpfiles.d**, not edited `/etc/passwd`/`group`:
  overriding those files would clobber groups created by packages.
- **sshd not enabled** on the live medium (releng enables it); `sudo systemctl start sshd` if needed.
- **Desktop: KDE Plasma 6 (Wayland)**, by user decision 2026-12-20, replacing
  Hyprland + Quickshell. Minimal set (plasma-desktop + plasma-nm/pa, powerdevil,
  kscreen, KDE apps), not plasma-meta: no Discover (PackageKit on Arch is
  discouraged). Accent from branding via /etc/xdg/kdeglobals.
- **Login: SDDM on KWin Wayland** (`/etc/sddm.conf.d/10-wayland.conf`). Live
  medium autologins `live` into Plasma; the installer deletes that file.
  plasma-login-manager exists but is new; revisit.
- **Default target graphical.target** (releng boots multi-user).
- **Keyboard on installs**: postinstall turns Calamares' X11 layout into
  /etc/xdg/kxkbrc (Plasma's system default).
- **ISO boot stays systemd-boot (UEFI) + syslinux (BIOS)** as archiso ships.
  Limine is for the installed system (Phase 2); archiso has no Limine bootmode.
- **Branding by placeholder rendering** at ISO build (`@DISTRO_NAME@`, `@ACCENT@`, ...).
  Source configs are templates; rendered copies live in `build/profile`.
- **Planner is pure Go, side effects in `internal/system`**: GUI and CLI can
  share it; it is unit-tested without root.
- **Module package ownership** = packages absent before enable. Simpler and
  safer than inferring from pacman's explicit/dependency reasons.
- **GUI apps (CachyOS-style), 2026-12-20**: Kiln Welcome (first steps,
  install button on the live medium, autostart a user can switch off) and Kiln
  Hub (modules, curated apps, kernels, updates), by user decision: hub as one
  app, welcome separate. Qt6/QML with one small C++ `Runner`; no business logic
  in the GUI: reads run `kilnctl --json`, changes run `pkexec kilnctl --yes`.
  Polkit action `org.kilnlinux.kilnctl` (auth_admin_keep) limited to
  /usr/bin/kilnctl; kilnctl refuses --modules-dir/--state/--apps under
  pkexec so a caller cannot steer root. Curated app list instead of full repo
  search (no AppStream dependency). Kernels: linux, linux-lts, linux-zen,
  linux-hardened; removing the running or last kernel is refused; GRUB menu
  regenerated after changes. Updates: checkupdates (no root, no partial upgrade).
- **linux-kiln kernel, 2026-12-20**: Arch's official `linux` package plus a
  generated diff (`scripts/sync-linux-kiln.sh`): Clang/LLVM with ThinLTO and
  `-march=x86-64-v3`, no docs subpackage, no extra patches. Modelled on
  CachyOS's default kernel minus what needs their profiles or patch set
  (AutoFDO, Propeller, CONFIG_CACHY). Arch's config already has 1000 Hz, full
  preemption, sched_ext and MGLRU, so no config tweaks beyond LTO. Ships on the
  ISO beside `linux`; postinstall keeps it only if glibc reports x86-64-v3
  support and then makes it GRUB's default (GRUB_TOP_LEVEL); `linux` stays as
  the fallback entry. Cost: rebuild for every Arch kernel release, 1 h+ each.
  No public repo yet, so `kilnctl kernel install linux-kiln` works only where
  the package is reachable.
- **Mars visual theme, name stays Kiln (2026-12-20)**: a distro called "Mars"
  already exists (getmars.dev), so the name is unchanged and its dithered
  Olympus Mons artwork is not imitated. `scripts/install-theme.sh` adds a
  Plasma global theme (`org.<id>.desktop`: Breeze plus the "Kiln Mars" colour
  scheme and mars.png as the default wallpaper), writes the colours into
  /etc/xdg/kdeglobals (KDE apps read colours from there, not from the scheme
  file), and sets SDDM's Breeze background (theme.conf.user), the installer
  slideshow background and the BIOS boot splash. Only files no package owns.
  Wallpapers ship as PNG (about 57 MB): the build host has no JPEG encoder
  that reads PNG or SVG.
- **Custom KDE theme pieces (2026-12-20)**: own SDDM login screen
  (branding/sddm/kiln, Qt 6, QtQuick + Basic controls only, so it does not
  depend on Plasma's style), Konsole colours and profile, and Breeze window
  border settings. All colours come from the Kiln website palette. Panel style
  and icons stay Breeze: hundreds of SVGs to keep working across Plasma
  releases. Boot menu fonts Sora and Instrument Sans are bundled (OFL, from
  the website's Fontsource packages; not in Arch). Colours and the login
  screen's font were replaced by the Kiln look (below).
- **Kiln Hub on Kirigami (2026-12-20)**: rewritten from plain Qt Quick
  Controls to Kirigami (already on the ISO with qqc2-desktop-style), so it
  looks and behaves like Plasma's own apps. Sidebar pages (Apps, Modules,
  Kernels, Updates); apps get search and category filters; module switches
  show the kilnctl --dry-run plan (packages, size, services) before the
  password prompt; updates are checked on start.
- **Logo: the website's K (2026-12-20)**: replaced the striped triangle, which
  read close to Arch's own triangle and blurred at panel sizes. One mark for the
  site and the OS: K with an ember half-sun. Replaced by the planet logo
  (2026-12-21, below).
- **Release codename "Mars" (2026-12-20)**: like Debian's "trixie". Kiln is
  rolling, so the codename names the release series, not a frozen version. Set
  once in branding.env (DISTRO_CODENAME); appears in os-release (VERSION,
  VERSION_CODENAME=mars, PRETTY_NAME "Kiln Linux (Mars)"), so fastfetch and
  hostnamectl show it, and in the installer's versioned name.
- **Power profiles via power-profiles-daemon (2026-12-20)**: shipped and enabled
  on every install; Plasma's battery applet is the GUI, `kilnctl profile
  list|set` the CLI (powersave, balanced, performance; only those the machine
  supports). Gaming is GameMode in the gaming module, not a separate profile.
  The laptop module only held power-profiles-daemon, so it was removed. Not
  built: power limits, I/O scheduler, refresh-rate or indexing tweaks; they
  vary per machine and are hard to make reliable.
- **Signed [kiln] repository on GitHub Releases (2026-12-20)**: Kiln's packages
  reach users through a pacman repository served from the `repo` release of
  kilnlinux/Kiln-Linux (DISTRO_REPO_URL). Free, no server; files under 2 GB,
  no ':' in names. Packages and database are signed locally with a key that
  never enters git or CI; kiln-keyring ships the public half. ISOs only get
  [kiln] when kiln-keyring is built and the repo answers, since an unreachable
  repo breaks every -Syu. Key has no expiry (an expired key would break all
  users' updates); compromise is handled by revocation.
- **kilnctl and definitions ship in kiln-apps (2026-12-20)**: they were copied
  into the ISO, so installed systems could never update them.
- **Update notifications, not unattended updates (2026-12-20)**: a daily user
  timer runs checkupdates and notifies, with a button to Kiln Hub. Unattended
  -Syu on Arch can leave a half-upgraded system and hides steps that need the
  user (reboots, .pacnew files).
- **linux-kiln in its own repository (2026-12-20)**: kilnlinux/kiln-kernel,
  included here as the packages/linux-kiln submodule.
- **Plasma layout: top bar and dock (2026-12-20)**: inspired by tiling-desktop
  setups the owner likes (getmars.dev): a thin floating top bar (menu,
  desktops, clock, tray) and a centred floating dock that dodges windows, both
  translucent with KWin blur; Konsole translucent; lock screen on the Kiln
  wallpaper. General style only: no other distribution's artwork, icons or
  wording. Applies to new users (the global theme's layout script).
- **Kiln Welcome: tour over a 3D Mars (2026-12-20)**: six slides, each turning
  the globe to a named landmark. The globe is a fragment shader over NASA /
  JPL / USGS's public-domain Viking colour mosaic (4096×2048, 2.2 MB, in the
  binary's resources) rather than Qt Quick 3D, which would add a 22 MB
  dependency for one sphere. Polar landmarks avoided: the map is smeared there.
- **Mars wallpaper on every desktop, nothing more (2026-12-20)**: the extra
  desktops stay upstream-stock except for the default wallpaper
  (/usr/share/kiln/background.png): a gschema override (GNOME, Budgie,
  Cinnamon, MATE), xfconf and pcmanfm-qt system defaults (Xfce, LXQt), a sway
  config.d drop-in, and /etc/skel configs for COSMIC and Hyprland (whose skel
  config loads upstream's example, then sets swaybg). All paths checked as
  owned by no Arch package, so desktop installs cannot conflict. Theming
  colours and panels for nine desktops was judged too much upkeep.
- **Shell prompt: Starship on bash (2026-12-20)**: bash stays the default
  shell, so Arch Wiki commands work as written. Starship (extra, 12 MB) draws a
  two-line prompt in Kiln colours from /etc/kiln/starship.toml; a pacman hook
  adds one source line to /etc/bash.bashrc (a config file, so pacman keeps it
  on bash updates). A user's ~/.config/starship.toml replaces Kiln's; the text
  console keeps Arch's prompt. Symbols limited to what IBM Plex Mono has.
- **distroctl renamed kilnctl (2026-12-20)**: matches the website. No
  compatibility link: no released system has shipped distroctl yet.
  kiln-apps 0.3.0 replaces it; the polkit action is org.kilnlinux.kilnctl.
- **Apps as submodules (2026-12-20)**: Kiln Hub and Kiln Welcome are built
  from their own repositories (apps/control-hub, apps/Kiln-Welcome), as the
  kernel already was, instead of from copies kept in sync by hand. Changing
  an app: commit and push in its repository, then commit the new submodule
  pointer here. Kiln-Linux keeps only what is distro-wide: the kilnctl polkit
  policy and the update notifier.
- **Hyprland with the Kiln look (2026-12-20)**: the Hyprland option keeps
  upstream's example config (loaded with dofile, so keys and layouts follow
  upstream) and adds Kiln colours, rounding, blur, and what upstream leaves
  out: wallpaper, Waybar, mako and the polkit agent at login. Waybar, mako
  and kitty get Kiln configs in /etc/skel (kitty and mako also on other
  desktops). Bar labels are text, not icon glyphs: no Nerd Font is shipped.
- **Kiln look: glass, minimal, Material 3 (owner decision 2026-12-21)**: one
  style for Plasma, the login screen, Kiln Hub and Kiln Welcome, from an
  approved Kiln Hub mockup. Glass: translucent surfaces with blur, solid tinted
  when blur is unavailable (no compositor, SDDM's software renderer). Minimal:
  sentence case, one typeface (Instrument Sans, now Plasma's UI font; Latin
  only, other scripts fall back to Noto), no monospace labels or hairline rules.
  Material 3: tonal palettes from the logo orange #f94c01 (scripts/palette.py,
  CIELAB tones, no library; values committed), pill buttons and chips, rounded
  cards. The accent is the palette's primary #ffb599; Plasma's accent from the
  wallpaper stays off so it cannot override the palette. Built only from what
  Breeze and KWin offer: colour scheme, translucent Breeze menus, blur
  strength. Breeze's window corner radius is fixed, so windows are not 28 px
  round, and panel radius needs a Plasma style; both would need a custom KWin
  effect or Plasma style, not built without the owner's go-ahead. Not an
  imitation of getmars.dev: no Olympus Mons art, no terminal-voice styling.
  GNOME, Xfce, COSMIC and Hyprland keep their current looks.
- **Logo: the owner's planet (owner decision 2026-12-21)**: orange planet, red crescent and moon, redrawn from fitted circles by scripts/logo.py (source.png kept for reference; a bolder drawing for 16-24 px); the palette is re-seeded from its orange (was ember #e76b36), so primary moves from #ffb08a to #ffb599.
- **Material 3 for KDE (owner decision 2026-12-21)**: Qt apps use the KilnM3 Kvantum theme and Plasma the "Kiln M3" Plasma Style, both generated at build time from scripts/palette.py (scripts/kvantum.py, scripts/plasma-style.py) so a re-seed restyles them; window decorations are the Kiln M3 Aurorae theme (below). Kvantum has no per-button variants, so buttons are filled tonal everywhere (no outlined variant) and Kiln Welcome (QtQuick Basic) and Kiln Hub (own controls) are unaffected.
- **Window decoration: Kiln M3 Aurorae theme (owner decision 2026-12-21)**: KWin's SVG decoration engine, generated by scripts/aurorae.py from scripts/palette.py; chosen over a custom KWin decoration plugin because SVGs need no compiled code to keep building against each KDecoration/KWin release. Circular tonal buttons in 30 px targets (close turns error-red on hover, toggles primary), rounded top corners, no side borders; the title bar is opaque in the window colour so it runs into the toolbar (translucent, it showed what was behind it as hard-edged tints). Breeze stays installed as the fallback.
- **Icons: Colloid, orange variant (owner decision 2026-12-21)**: chosen from a Breeze/Papirus/Colloid/Tela-circle comparison; packaged in [kiln] (packages/colloid-icon-theme, pinned upstream tag with checksum; rebuild on upstream releases). Only Colloid-Orange{,-Light,-Dark} ship (37 MB): its orange folders are fixed, where the default variant tints them with the colour scheme and they vanished against the dark tonal selection. Default is Colloid-Orange-Dark; it inherits breeze, which stays installed as the fallback.
- **Alacritty is Plasma's default terminal (owner decision 2026-12-21)**: dock, Ctrl+Alt+T and kdeglobals point to it, styled like Konsole (/etc/xdg/alacritty/alacritty.toml); Konsole stays installed as the fallback.
- **Performance: a few defaults, the rest in the gaming module (2026-12-21)**: zram sysctls, systemd-oomd with two opt-in drop-ins (not on the live medium), Baloo names only, weekly reflector without a country; scx_lavd and NTSync only with gaming. No mitigations=off, v3 rebuilds or ananicy: too much risk or upkeep.
- **License: MIT**, copied from the sibling KilnLinuxArch project (same contributors).
- **One Go dependency: BurntSushi/toml** (stdlib has no TOML; spec requires TOML).
- **Installer: Calamares 3.4.2, built from the AUR PKGBUILD** (`packages/calamares`,
  python added to depends) in a disposable chroot into a local repo
  (`repo/x86_64/kiln.db`). Arch has no official Calamares package.
- **Offline install via unpackfs**: copies the live squashfs, then kernel and
  microcode from the ISO medium (mkarchiso empties /boot in the squashfs).
  `/usr/local/lib/installer/postinstall` strips live-only files and packages.
  Trade-off: the installed system carries the ISO's package set, minus the
  live-only list; no network needed.
- **Installed bootloader: GRUB, not Limine/systemd-boot.** Upstream Calamares
  has no Limine support. Its systemd-boot path uses kernel-install, which Arch's
  mkinitcpio pacman hooks don't drive, so entries would go stale after a kernel
  update. GRUB reads kernels from /boot on the root fs (snapshotted together
  with modules); luks1 because GRUB unlocks /boot. Revisit Limine later.
- **Btrfs default, ext4 offered.** Subvolumes @, @home, @cache, @log (Calamares
  defaults) and @snapshots, all mounted noatime,compress=zstd:1 (owner decision
  2026-12-21): fewer writes, and reading files does not make snapshots grow. Swap: none or file; zram-generator always.
- **Snapshots from Arch packages (2026-12-21)**: snapper, snap-pac, grub-btrfs
  (grub-btrfsd, and its overlayfs hook so read-only snapshots boot) and
  btrfs-assistant; our part is one setup script the installer runs on Btrfs.
  Snapshots sit in a top-level @snapshots, not inside @, so they survive @
  being replaced. Limits are ranges (4-20 around transactions, 4-10 for full
  upgrades, 1-5 hourly, 1-7 daily): snapper drops to the lower number when less
  than 20% of the disk is free. No quotas: they slow Btrfs down, and only
  SPACE_LIMIT needs them.
- **Restore with Btrfs Assistant, not `snapper rollback` (2026-12-21)**:
  rollback switches the default subvolume, but GRUB (its prefix and Arch's
  10_linux) and fstab name @ explicitly, and it fails in an overlay-booted
  snapshot. openSUSE patches GRUB for this; we do not want to carry that. Btrfs
  Assistant replaces @ itself. It needs a Subvol-Mapping line, written at install.
- **pacman's lock is removed at boot (2026-12-21)**: snap-pac's snapshots all
  contain it, so pacman would refuse to run after a restore (tmpfiles.d, boot only).
- **`kilnctl update` (2026-12-21)**: `update apply` stays as an alias for Kiln
  Hub. It takes no snapshot itself (snap-pac does) and compares /boot with
  /usr/lib/modules afterwards, because pacman reports success even when the
  mkinitcpio hook fails. Changes are refused inside a booted snapshot.
- **Root locked on install** (releng ships empty root password); wheel + sudo.
- **Installer location lookup on, no log upload**: the locale page pre-selects
  time zone (and from it language and keyboard) through one request to
  geoip.kde.org, as other Calamares distros do; offline it falls back to
  Europe/London. Nothing is stored or uploaded; no log upload server. (2026-12-20:
  was off; turned on at the owner's request.)
  The only request is the welcome page's internet check (archlinux.org).
- **Extra desktops at install time (2026-12-20)**: Calamares netinstall page
  offers GNOME, Xfce, Cinnamon, MATE, LXQt, Budgie, COSMIC, Hyprland, Sway on
  top of the offline Plasma base. Online only (`packages` skips without
  internet), always after a full -Sy/-Su so it is never a partial upgrade.
  SDDM stays the login manager for all; new users start in Plasma. Desktops are
  upstream defaults, no Kiln theming. Not kilnctl modules: they install
  package groups, which the module ownership tracking does not model.
- **No linux-lts yet** on the ISO/installs (spec wants a fallback kernel): ~150 MB
  and boot-menu work; next.
- **Hub Settings** uses kilnctl for the user timer, Flatpak module, terminal-only kiln/paru and guarded multilib edits. Arch flatpak ships Flathub.

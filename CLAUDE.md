# Kiln Linux: notes for Claude

Claude maintains and directs Kiln: it picks the next work, ships it through
branches and pull requests, merges its own PRs once CI passes, and cuts
releases. Ask the owner first only for steps that are hard to undo outside
the repos: deleting repos, releases or tags; force-pushing `main`; changing
repo visibility; posting to outside communities.

## Direction

"A normal distro like CachyOS that stays light on old laptops." Defaults:
XFCE, Firefox, LibreOffice, VLC, zram swap, and the Kiln Control Center
(`packages/kiln-center`). Every claim about lightness is measured, never
guessed: `DESKTOP=xfce make e2e` writes `free -m` to
`build/e2e/xfce-uefi-systemd-boot/serial-boot.log`.

Not wanted until users ask: Calamares, more desktops, AUR support, a service
manager, CPU-governor or swappiness tweaks.

## Repos

- `kilnlinux/Kiln-Linux`: this repo (ISO, installer, profiles, branding).
- `kilnlinux/kiln-package-manager`: `packages/kiln`, a pinned submodule.
- `kilnlinux/control-center`: `packages/kiln-center`, a pinned submodule.

Submodule changes go to their own repo first: PR, merge, tag `vX.Y.Z` (its
workflow attaches the package to the release, which is how installed systems
update through `kiln-update`), then bump the pointer here.

## Checks

- `make test` before every PR (CONTRIBUTING.md lists what it runs).
- ISO or installer changes: `make iso`, then `DESKTOP=xfce make e2e`; look at
  the screenshots in `build/e2e/*/` before merging.
- The build host may be CachyOS: `scripts/build.sh` forces Arch's generic
  makepkg flags. Never pin a dependency to a host-specific version.

## Releases

Tag `vX.Y.Z` on `main`, build the ISO from the tag (it stamps the release
into `build.json`), run the XFCE e2e, push the tag, then
`gh release create` with: the ISO, its `.sha256`, and the built packages
whose PKGBUILD `url` is this repo (`kiln-updates`, `kiln-branding`), from
`build/repo/`. Notes follow the v0.1.2 release: download, dd command,
Fixed or New, Tested, Not tested yet.

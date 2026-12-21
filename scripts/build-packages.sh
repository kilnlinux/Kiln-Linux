#!/usr/bin/env bash
# Build packages/*/PKGBUILD in a disposable Arch chroot (build/chroot) as an
# unprivileged user, then publish them to the local repo repo/x86_64/kiln.db.
# The host gets no packages installed. Needs root (pacstrap, arch-chroot).
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $EUID -eq 0 ]] || { echo "build-packages: run as root (sudo make packages)" >&2; exit 1; }
chroot=build/chroot
repo=repo/x86_64
mkdir -p build "$repo"
# build/ itself (not its contents) stays the invoking user's: `make run` creates build/vm here.
[[ -z ${SUDO_UID:-} ]] || chown "$SUDO_UID:$SUDO_GID" build

# A chroot whose files lost root ownership (an earlier build-iso.sh chowned it)
# has a broken sudo; start over.
if [[ -f $chroot/.ready && $(stat -c %u "$chroot/usr/bin/sudo") != 0 ]]; then
    echo "build-packages: chroot ownership is broken, recreating it"
    rm -f "$chroot/.ready"
fi
if [[ ! -f $chroot/.ready ]]; then
    rm -rf "$chroot"; mkdir -p "$chroot"
    pacstrap -C archiso/pacman.conf "$chroot" base-devel
    arch-chroot "$chroot" useradd -m builder
    echo 'builder ALL=(root) NOPASSWD: /usr/bin/pacman' > "$chroot/etc/sudoers.d/builder"
    touch "$chroot/.ready"
fi
# pacman's free-space check needs the root to be a mountpoint; a plain directory
# fails with "could not determine cachedir mount point".
mountpoint -q "$chroot" || mount --bind "$chroot" "$chroot"
trap 'umount "$chroot" 2>/dev/null || true' EXIT
arch-chroot "$chroot" pacman -Syu --noconfirm

# ONLY=name builds just that package (linux-kiln takes an hour or more).
# The local repo is unsigned: it only feeds ISO builds. `make publish` signs
# packages and the database before anything reaches users.
# Rebuilt from scratch after every package, so an interrupted run never leaves
# the database describing files that have since been replaced (--new would also
# keep a stale checksum for a package rebuilt at the same version).
update_db() {
    rm -f "$repo"/kiln.{db,files}{,.tar.gz,.tar.gz.old}
    repo-add -q "$repo/kiln.db.tar.gz" "$repo"/*.pkg.tar.zst
}

for dir in packages/${ONLY:-*}/; do
    name=$(basename "$dir")
    if [[ $name == kiln-keyring && ! -s $dir/kiln.gpg ]]; then
        echo "==> kiln-keyring: no signing key yet (make keygen), skipping"
        continue
    fi
    # Skip a versioned package whose file is already in the repo; kiln-apps
    # builds from this repo's source, so it is always rebuilt.
    if [[ $name != kiln-apps ]]; then
        # shellcheck disable=SC1091
        ver=$(source "$dir/PKGBUILD" && echo "$pkgname-$pkgver-$pkgrel")
        if compgen -G "$repo/$ver-*.pkg.tar.zst" >/dev/null; then
            echo "==> $name: $ver already built, skipping"
            continue
        fi
    fi
    echo "==> building $name"
    rm -rf "$chroot/home/builder/$name"
    cp -r "$dir" "$chroot/home/builder/$name"
    # First-party packages build from this repository's source.
    if [[ $name == kiln-apps ]]; then
        for m in apps/control-hub apps/Kiln-Welcome; do
            [[ -f $m/CMakeLists.txt ]] || { echo "build-packages: $m is empty; run: git submodule update --init" >&2; exit 1; }
        done
        mkdir "$chroot/home/builder/$name/kiln"
        cp -r apps cmd internal modules go.mod go.sum apps.toml "$chroot/home/builder/$name/kiln/"
    fi
    arch-chroot "$chroot" chown -R builder: "/home/builder/$name"
    # Signing keys shipped with the PKGBUILD (Arch's keys/pgp layout) verify sources.
    if [[ -d $dir/keys/pgp ]]; then
        arch-chroot "$chroot" su builder -c "gpg --batch --import ~/$name/keys/pgp/*.asc"
    fi
    # The chroot's stock makepkg.conf builds on one thread; use every core.
    # SRCDEST outlives the package directory, so sources (the 155 MB kernel
    # tarball) are downloaded once, then checked against their checksums.
    arch-chroot "$chroot" su builder -c "mkdir -p ~/sources && cd ~/$name && SRCDEST=~/sources MAKEFLAGS=-j$(nproc) makepkg --syncdeps --noconfirm --cleanbuild --force" \
        2>&1 | tee "build/$name.log"
    cp "$chroot/home/builder/$name"/*.pkg.tar.zst "$repo/"
    update_db
done

[[ -n ${SUDO_UID:-} ]] && chown -R "$SUDO_UID:$SUDO_GID" repo build/*.log

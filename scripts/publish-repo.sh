#!/usr/bin/env bash
# Sign the packages in repo/x86_64 and publish them, with a signed database,
# as assets of a GitHub release: the [kiln] pacman repository at
# $DISTRO_REPO_URL. Run as yourself (your gpg key, your gh login), after
# `sudo make packages`. Needs: gpg, gh, repo-add.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $EUID -ne 0 ]] || { echo "publish: run as your user, not root" >&2; exit 1; }
# shellcheck source=../branding/branding.env
. branding/branding.env
trusted=packages/kiln-keyring/kiln-trusted
[[ -s $trusted ]] || { echo "publish: no signing key; run 'make keygen' first" >&2; exit 1; }
key=$(cut -d: -f1 "$trusted")
gpg --list-secret-keys "$key" >/dev/null 2>&1 || { echo "publish: private key $key is not in your gpg keyring" >&2; exit 1; }
# https://github.com/OWNER/NAME/releases/download/TAG
[[ $DISTRO_REPO_URL =~ ^https://github\.com/([^/]+/[^/]+)/releases/download/([^/]+)$ ]] ||
    { echo "publish: DISTRO_REPO_URL is not a GitHub release URL: $DISTRO_REPO_URL" >&2; exit 1; }
gh_repo=${BASH_REMATCH[1]} tag=${BASH_REMATCH[2]}

src=repo/x86_64
[[ -f $src/kiln.db.tar.gz ]] || { echo "publish: $src has no database; run 'sudo make packages'" >&2; exit 1; }
# Publish exactly the packages the local database lists (the newest build of
# each), never stale files lying next to them. Debug packages stay local.
mapfile -t pkgs < <(tar -xzOf "$src/kiln.db.tar.gz" --wildcards '*/desc' |
    awk 'f {print; f=0} /^%FILENAME%$/ {f=1}' | grep -v -- '-debug-' | sort)
((${#pkgs[@]})) || { echo "publish: the database lists no packages" >&2; exit 1; }

out=build/publish
rm -rf "$out"; mkdir -p "$out"
for p in "${pkgs[@]}"; do
    # GitHub rewrites unusual characters in asset names (an epoch's ':'), which
    # would break pacman's download URL.
    [[ $p =~ ^[A-Za-z0-9._+-]+$ ]] || { echo "publish: $p: name GitHub cannot serve unchanged" >&2; exit 1; }
    cp "$src/$p" "$out/"
    gpg --batch --yes --local-user "$key" --detach-sign --no-armor "$out/$p"
done
repo-add --sign --key "$key" --verify "$out/kiln.db.tar.gz" "$out"/*.pkg.tar.zst
# pacman fetches kiln.db and kiln.files; upload real files, not symlinks.
for f in kiln.db kiln.files; do
    cp --remove-destination "$out/$f.tar.gz" "$out/$f"
    cp --remove-destination "$out/$f.tar.gz.sig" "$out/$f.sig"
done

gh release view "$tag" -R "$gh_repo" >/dev/null 2>&1 ||
    gh release create "$tag" -R "$gh_repo" --prerelease --title "Kiln package repository (x86_64)" \
        --notes "Signed pacman repository for Kiln Linux, used by the [kiln] entry in /etc/pacman.conf. Not a release: the files here change with every package update."
# Packages first, database last, so the database never names a missing file.
gh release upload "$tag" -R "$gh_repo" --clobber "$out"/*.pkg.tar.zst "$out"/*.pkg.tar.zst.sig
gh release upload "$tag" -R "$gh_repo" --clobber "$out"/kiln.{db,files}{,.sig}

# Remove assets the new database no longer lists (older package versions).
keep=$(cd "$out" && printf '%s\n' *.pkg.tar.zst *.pkg.tar.zst.sig kiln.db kiln.db.sig kiln.files kiln.files.sig)
gh release view "$tag" -R "$gh_repo" --json assets -q '.assets[].name' | while read -r a; do
    grep -qxF "$a" <<<"$keep" || gh release delete-asset "$tag" "$a" -R "$gh_repo" -y
done
echo "publish: ${#pkgs[@]} packages live at $DISTRO_REPO_URL"

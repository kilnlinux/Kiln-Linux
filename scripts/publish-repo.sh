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
listing=$(tar -xzOf "$src/kiln.db.tar.gz" --wildcards '*/desc' |
    awk 'f {if (NF && !/-debug-/) print; f=0} /^%FILENAME%$/ {f=1}' | sort)
[[ -n $listing ]] || { echo "publish: the database lists no packages" >&2; exit 1; }
mapfile -t pkgs <<<"$listing"

out=build/publish
rm -rf "$out"; mkdir -p "$out"
for p in "${pkgs[@]}"; do
    # GitHub rewrites unusual characters in asset names (an epoch's ':'), which
    # would break pacman's download URL.
    [[ $p =~ ^[A-Za-z0-9._+-]+\.pkg\.tar\.zst$ ]] || { echo "publish: $p: name GitHub cannot serve unchanged" >&2; exit 1; }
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
# A package already online with the same SHA-256 is skipped with its .sig: the
# old signature still matches it, and re-uploading would make it 404 for the
# whole upload (minutes for linux-kiln). --clobber is left for changed files.
release_id=$(gh api "repos/$gh_repo/releases/tags/$tag" -q .id)
assets=$(gh api "repos/$gh_repo/releases/$release_id/assets" --paginate -q '.[] | "\(.name) \(.digest)"')
declare -A online
while read -r name digest; do
    [[ -n $name ]] && online[$name]=$digest
done <<<"$assets"
upload=()
for p in "${pkgs[@]}"; do
    if [[ -v online[$p] ]]; then
        digest=$(sha256sum "$out/$p")
        if [[ ${online[$p]} != "sha256:${digest%% *}" ]]; then
            echo "publish: cannot verify identical contents for $p; check the remote digest or bump pkgrel" >&2
            exit 1
        fi
        echo "publish: $p unchanged, skipped"
    elif [[ -v online[$p.sig] ]]; then
        echo "publish: orphan signature $p.sig; inspect the release before retrying" >&2
        exit 1
    else
        upload+=("$out/$p")
    fi
    [[ -v online[$p.sig] ]] || upload+=("$out/$p.sig")
done
((${#upload[@]})) && gh release upload "$tag" -R "$gh_repo" "${upload[@]}"

# Database: upload under a temporary name, then swap it in by renaming. pacman
# can only miss it between the delete and the rename, not for a whole upload.
# shortcut: GitHub has no atomic replace, so a sub-second gap remains; pacman -Sy retries fix it.
for f in kiln.db kiln.db.sig kiln.files kiln.files.sig; do
    cp "$out/$f" "$out/$f.new"
    gh release upload "$tag" -R "$gh_repo" --clobber "$out/$f.new"
done
asset_id() { gh api "repos/$gh_repo/releases/$release_id/assets" --paginate -q ".[] | select(.name==\"$1\") | .id"; }
for f in kiln.db kiln.db.sig kiln.files kiln.files.sig; do
    old=$(asset_id "$f") new=$(asset_id "$f.new")
    [[ -n $new ]] || { echo "publish: upload of $f.new not found" >&2; exit 1; }
    [[ -z $old ]] || gh api -X DELETE "repos/$gh_repo/releases/assets/$old" >/dev/null
    gh api -X PATCH "repos/$gh_repo/releases/assets/$new" -f name="$f" >/dev/null
done

# Remove assets the new database no longer lists (older package versions).
keep=$(cd "$out" && printf '%s\n' *.pkg.tar.zst *.pkg.tar.zst.sig kiln.db kiln.db.sig kiln.files kiln.files.sig)
gh release view "$tag" -R "$gh_repo" --json assets -q '.assets[].name' | while read -r a; do
    grep -qxF "$a" <<<"$keep" || gh release delete-asset "$tag" "$a" -R "$gh_repo" -y
done
echo "publish: ${#pkgs[@]} packages live at $DISTRO_REPO_URL"

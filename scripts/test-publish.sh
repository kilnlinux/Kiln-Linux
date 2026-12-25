#!/usr/bin/env bash
# Exercise the publisher in a disposable repository with no credentials or network.
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/scripts"
cp "$(dirname "$0")/publish-repo.sh" "$tmp/scripts/"
cd "$tmp"
mkdir -p packages/kiln-keyring branding repo/x86_64 pkg
echo test > packages/kiln-keyring/kiln-trusted
echo DISTRO_REPO_URL=https://github.com/example/test/releases/download/test > branding/branding.env
export pkg=test-1-1-any.pkg.tar.zst
printf '%%FILENAME%%\n%s\n' "$pkg" > pkg/desc
tar -czf repo/x86_64/kiln.db.tar.gz pkg/desc
echo contents > "repo/x86_64/$pkg"
digest=$(sha256sum "repo/x86_64/$pkg")

gpg() {
    [[ $1 == --list-secret-keys ]] || touch "${!#}.sig"
}
repo-add() {
    touch build/publish/kiln.{db,files}.tar.gz{,.sig}
}
gh() {
    case "$1 $2" in
        'release view') ;;
        'release upload') echo "$*" >> uploads ;;
        'api repos/example/test/releases/tags/test') echo 1 ;;
        'api repos/example/test/releases/1/assets')
            if [[ $* == *digest* ]]; then
                [[ $inventory != error ]] || return 1
                echo "$inventory"
            elif [[ $* == *.new* ]]; then echo 2
            fi ;;
        'api -X') ;;
        *) return 1 ;;
    esac
}
export -f gpg repo-add gh
for inventory in error "$pkg null" "$pkg sha256:changed" "$pkg.sig null"; do
    if inventory="$inventory" bash scripts/publish-repo.sh >log 2>&1; then exit 1; fi
    [[ ! -e uploads ]]
done

inventory="" bash scripts/publish-repo.sh >log
grep -Fxq "release upload test -R example/test build/publish/$pkg build/publish/$pkg.sig" uploads

: > uploads
inventory="$pkg sha256:${digest%% *}" bash scripts/publish-repo.sh >log
grep -Fxq "release upload test -R example/test build/publish/$pkg.sig" uploads

: > uploads
inventory="$pkg sha256:${digest%% *}
$pkg.sig null" bash scripts/publish-repo.sh >log
if grep -Fq "$pkg" uploads; then exit 1; fi

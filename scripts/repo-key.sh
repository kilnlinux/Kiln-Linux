#!/usr/bin/env bash
# One-time: create the key that signs Kiln's packages, and put its PUBLIC half
# in packages/kiln-keyring so users' pacman trusts it. The private key stays in
# your ~/.gnupg: never commit it, never give it to CI. Run as yourself, not root.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $EUID -ne 0 ]] || { echo "repo-key: run as your user, not root" >&2; exit 1; }
k=packages/kiln-keyring
if [[ -s $k/kiln-trusted ]]; then
    echo "repo-key: a signing key already exists: $(cut -d: -f1 "$k/kiln-trusted")" >&2
    exit 1
fi
uid="Kiln Linux Package Signing"
# No expiry: an expired key would make every user's updates fail until a new
# keyring reached them. Compromise is handled by revocation instead.
gpg --quick-generate-key "$uid" ed25519 sign never
fpr=$(gpg --with-colons --list-keys "$uid" | awk -F: '/^fpr/ {print $10; exit}')
gpg --export "$fpr" > "$k/kiln.gpg"
echo "$fpr:4:" > "$k/kiln-trusted"
: > "$k/kiln-revoked"
cat <<MSG

Signing key created: $fpr
Public key written to $k/ (commit those three files).

Back up the private key now, somewhere offline (a USB stick in a drawer):
  gpg --export-secret-keys --armor $fpr > kiln-signing-key.asc
and the revocation certificate gpg made for it:
  ~/.gnupg/openpgp-revocs.d/$fpr.rev
Lose the private key and you cannot ship updates users will accept.
MSG

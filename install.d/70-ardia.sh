#!/usr/bin/env bash
# Ardia browser (nightly channel) from its own signed pacman repository, so
# `omarchy update` updates it. The AUR packages lag behind or fail checksums.
#
# The pre-refresh-pacman hook in the "ardia" stow package adds the repository,
# and adds it back whenever Omarchy rewrites /etc/pacman.conf.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOK="$REPO/ardia/.config/omarchy/hooks/pre-refresh-pacman.d/ardia-repo"
KEY_URL="https://ardia.dev/arch/ardia.asc"
# Also published in scripts/linux/linux-port.md of github.com/ardia-browser/ardia
FINGERPRINT="A7B4D2851BB44561DD10C03B484742F0A39B0332"

if [[ $(uname -m) != x86_64 ]]; then
  echo "  Ardia's pacman repository is x86_64 only; skipping"
  exit 0
fi

# Trust the key only if it is exactly the one pinned above.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl -fLSs "$KEY_URL" -o "$tmp/ardia.asc"
found=$(GNUPGHOME="$tmp" gpg --batch --show-keys --with-colons "$tmp/ardia.asc" 2>/dev/null |
  awk -F: '$1 == "pub" { want = 1 } $1 == "fpr" && want { print $10; want = 0 }')
if [[ $found != "$FINGERPRINT" ]]; then
  echo "  Ardia's signing key doesn't match the pinned fingerprint; not trusting it." >&2
  exit 1
fi
sudo pacman-key --add "$tmp/ardia.asc"
sudo pacman-key --lsign-key "$FINGERPRINT"

bash "$HOOK"

# Refresh only Ardia's database: refreshing all of them without upgrading would
# leave the system open to a partial upgrade. `omarchy update` does the rest.
conf="$tmp/pacman.conf"
awk '/^\[/ { keep = ($0 == "[options]" || $0 == "[ardia-nightly]") } keep' \
  /etc/pacman.conf >"$conf"
sudo pacman --config "$conf" -Sy

# ardia-bin conflicts with the AUR builds, so those go first. Download before
# removing, so a failed download doesn't leave the machine without Ardia.
sudo pacman -Sw --noconfirm ardia-nightly/ardia-bin
for old in ardia-nightly-bin unofficial-ardia-bin; do
  if pacman -Qq "$old" >/dev/null 2>&1; then
    sudo pacman -R --noconfirm "$old"
  fi
done
sudo pacman -S --needed --noconfirm ardia-nightly/ardia-bin

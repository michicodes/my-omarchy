#!/usr/bin/env bash
# The michi.codes Omarchy theme: Tokyo Night's dark with my teal (#29B7B3) as the
# accent and macOS Rosa (#F74F9E) as the secondary accent.
#
# The theme folder is copied, not stowed: Omarchy copies a theme folder as-is when
# applying it, so a symlinked colors.toml would break. The T3 Code template and
# its theme-set hook are in the "theme" stow package.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$REPO/themes/michi.codes"
DEST="$HOME/.config/omarchy/themes/michi.codes"

mkdir -p "$DEST/backgrounds"
install -m 0644 "$SRC/colors.toml" "$DEST/colors.toml"

while read -r name url; do
  [[ -z $name || $name == \#* ]] && continue
  [[ -s $DEST/backgrounds/$name ]] && continue
  echo "  downloading $name"
  tmp=$(mktemp --suffix=.jpg)
  if curl -fsSL "$url" -o "$tmp"; then
    # Strip metadata and keep very large images to a sane width.
    magick "$tmp" -strip -resize '6000x>' -quality 90 "$DEST/backgrounds/$name"
  else
    echo "  warning: couldn't download $name" >&2
  fi
  rm -f "$tmp"
done <"$SRC/backgrounds.txt"

omarchy theme set "michi.codes"

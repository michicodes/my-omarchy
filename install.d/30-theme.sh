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

# The background: a still of the screensaver's particle network, drawn
# at the largest screen's native size. The lock screen shows it blurred.
size=$(hyprctl -j monitors 2>/dev/null | jq -r 'max_by(.width * .height) | "\(.width) \(.height)"' 2>/dev/null || true)
read -r width height <<<"${size:-5120 2160}"
echo "  drawing 0-particles.png (${width}x${height})"
svg=$(mktemp --suffix=.svg)
python3 "$REPO/tools/field.py" "$svg" "$width" "$height"
rsvg-convert "$svg" -o "$DEST/backgrounds/0-particles.png"
rm -f "$svg"

omarchy theme set "michi.codes"
omarchy theme bg set "$HOME/.local/state/omarchy/current/theme/backgrounds/0-particles.png"

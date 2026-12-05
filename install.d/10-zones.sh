#!/usr/bin/env bash
# Floating Snap Zones (drag-to-snap) shell plugin, pinned to a reviewed commit,
# plus this repo's local patch (Dice five layout, hidden dock doesn't shrink zones).
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ID="io.github.austinwilkerson.zones"
URL="https://github.com/austinwilkerson/omarchy-zones"
PIN="9e4cce942d85adefb3811f4ed8743a4c970c37e7" # v0.5.1, security-reviewed
DIR="$HOME/.config/omarchy/plugins/$ID"
PATCH="$REPO/patches/omarchy-zones.patch"
SETTINGS="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/zones/settings.json"

if [[ ! -d $DIR/.git ]]; then
  omarchy plugin add "$URL" --yes
fi

if [[ $(git -C "$DIR" rev-parse HEAD) != "$PIN" ]]; then
  if ! git -C "$DIR" diff --quiet; then
    echo "  $DIR has local changes and isn't at the pinned commit; leaving it alone." >&2
    exit 1
  fi
  git -C "$DIR" fetch --quiet origin
  git -C "$DIR" checkout --quiet --detach "$PIN"
fi

if git -C "$DIR" apply --reverse --check "$PATCH" 2>/dev/null; then
  echo "  patch already applied"
else
  git -C "$DIR" apply "$PATCH"
  echo "  patch applied"
fi

if [[ ! -e $SETTINGS ]]; then
  mkdir -p "$(dirname "$SETTINGS")"
  cp "$REPO/state/zones-settings.json" "$SETTINGS"
fi

omarchy plugin enable "$ID"

#!/usr/bin/env bash
# Super+Tab window switcher with live previews: the omarchy-switcher shell
# plugin from github.com/michicodes/omarchy-switcher. bindings.lua loads the
# key bindings it ships (hypr/switcher.lua).
#
# OMARCHY_SWITCHER_DIR=/path/to/checkout links a local checkout instead, for
# working on the plugin.
set -euo pipefail

URL="https://github.com/michicodes/omarchy-switcher.git"
ID="omarchy-switcher"
TARGET="$HOME/.config/omarchy/plugins/$ID"

if [[ -n ${OMARCHY_SWITCHER_DIR:-} ]]; then
  mkdir -p "$(dirname "$TARGET")"
  ln -sfn "$OMARCHY_SWITCHER_DIR" "$TARGET"
  omarchy-shell -q shell rescanPlugins || true
  omarchy plugin enable "$ID"
elif [[ -L $TARGET ]]; then
  echo "  $TARGET is a link to a local checkout; leaving it alone"
elif [[ -d $TARGET/.git ]]; then
  omarchy plugin update "$ID" --yes
else
  omarchy plugin add "$URL" --enable --yes
fi

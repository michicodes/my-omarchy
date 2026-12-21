#!/usr/bin/env bash
# Mail and calendar: Mailspring and renCal (both AUR), as the default apps for
# mailto links and calendar files. bindings.lua puts them on Omarchy's own
# Email and Calendar keys.
#
# renCal follows the Omarchy theme by itself. Mailspring gets there through
# omamail (template, theme-set hook and Mailspring theme), pinned to a reviewed
# commit. This does what omamail's install.sh does, except:
#   - its live-reload plugin is left out: Mailspring 2 watches the theme folder
#     itself, and a plugin can read all mail
#   - core.theme is set here: omamail's hook skips a config that has none yet
#   - no `omarchy theme set`, which would also reset the wallpaper
set -euo pipefail

URL="https://github.com/pc799/omamail"
PIN="1aa0d53" # reviewed 2026-12-21
SRC="${XDG_CACHE_HOME:-$HOME/.cache}/omamail"
THEME="$HOME/.config/Mailspring/packages/omarchy"
CONFIG="$HOME/.config/Mailspring/config.json"

omarchy pkg add tidy # libtidy: needed by Mailspring's sync engine, missing from the AUR package's depends
omarchy pkg aur add mailspring-bin rencal-bin

xdg-mime default mailspring.desktop x-scheme-handler/mailto
xdg-mime default renCal.desktop text/calendar

[[ -d $SRC/.git ]] || git clone --quiet "$URL" "$SRC"
git -C "$SRC" cat-file -e "$PIN^{commit}" 2>/dev/null || git -C "$SRC" fetch --quiet origin
git -C "$SRC" checkout --quiet --detach "$PIN"

install -Dm644 "$SRC/templates/mailspring-ui-variables.less.tpl" \
  "$HOME/.config/omarchy/themed/mailspring-ui-variables.less.tpl"

# Named "mailspring", as omamail's uninstall.sh expects.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp "$SRC/hooks/mailspring-theme-hook.sh" "$tmp/mailspring"
omarchy hook install theme-set "$tmp/mailspring"

mkdir -p "$THEME"
cp -r "$SRC/theme/." "$THEME/"

# Mailspring writes its config on first start, and overwrites changes made
# while it runs.
if [[ ! -f $CONFIG ]]; then
  echo "  Start and quit Mailspring once, then run this script again to theme it." >&2
elif [[ $(jq -r '."*".core.theme // empty' "$CONFIG") != omarchy ]]; then
  if pgrep -f '/usr/lib/[m]ailspring/' >/dev/null; then
    echo "  Quit Mailspring, then run this script again to theme it." >&2
  else
    jq '."*".core.theme = "omarchy"' "$CONFIG" >"$tmp/config.json"
    cat "$tmp/config.json" >"$CONFIG"
  fi
fi

# Renders the template and runs the hook; keeps the current background.
omarchy theme refresh

#!/usr/bin/env bash
# Mail and calendar: Mailspring (AUR), also the default app for mailto links.
# bindings.lua puts it on Omarchy's own Email and Calendar keys, autostart.lua
# starts it hidden, so mail and calendar alerts arrive.
#
# It follows the Omarchy theme through omamail (template, theme-set hook and
# Mailspring theme), pinned to a reviewed commit. This does what omamail's
# install.sh does, except:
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
omarchy pkg aur add mailspring-bin

# Mailspring registers itself for mailto as Mailspring.desktop, but the AUR
# package installs mailspring.desktop, so links would go to another app. Give
# it a hidden launcher under the name it expects.
apps="$HOME/.local/share/applications"
mkdir -p "$apps"
cat >"$apps/Mailspring.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Mailspring
Exec=mailspring %U
Icon=mailspring
NoDisplay=true
MimeType=x-scheme-handler/mailto;x-scheme-handler/mailspring;
EOF
update-desktop-database "$apps"
xdg-mime default Mailspring.desktop x-scheme-handler/mailto x-scheme-handler/mailspring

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

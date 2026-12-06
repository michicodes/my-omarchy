#!/usr/bin/env bash
# Mac-style menu bar: this repo's bar plugins (bar/plugins/michi.*) and the bar
# layout (bar/layout.json), plus what the plugins read from:
#   - codexbar-cli (AUR): AI limits, pace, provider status and spend
#   - nct6687d-dkms-git (AUR): the MSI board's fan controller (NCT6687), loaded
#     at boot, for fan speeds in the telemetry widget. Only on MSI boards.
#
# The plugin folders are linked, not copied, so edits in the repo show up on
# the bar live (Omarchy reloads a plugin when one of its files changes).
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PLUGIN_ROOT="$HOME/.config/omarchy/plugins"
SHELL_JSON="$HOME/.config/omarchy/shell.json"
PLUGINS=(michi.status michi.agents-inline michi.istat michi.weather michi.calendar-badge)

omarchy pkg aur add codexbar-cli

if grep -qi "micro-star" /sys/class/dmi/id/board_vendor 2>/dev/null; then
  omarchy pkg add dkms
  omarchy pkg aur add nct6687d-dkms-git
  if [[ ! -f /etc/modules-load.d/nct6687.conf ]]; then
    echo nct6687 | sudo tee /etc/modules-load.d/nct6687.conf >/dev/null
  fi
  sudo modprobe nct6687 || echo "  nct6687 didn't load; fan speeds fall back to the GPU fan" >&2
fi

stamp="$(date +%s)"
mkdir -p "$PLUGIN_ROOT"
for id in "${PLUGINS[@]}"; do
  target="$PLUGIN_ROOT/$id"
  if [[ -e $target && ! -L $target ]]; then
    mv -- "$target" "$target.bak.$stamp"
    echo "  backed up $target -> $target.bak.$stamp"
  fi
  ln -sfn "$REPO/bar/plugins/$id" "$target"
done
omarchy-shell -q shell rescanPlugins || true
for id in "${PLUGINS[@]}"; do
  omarchy plugin enable "$id"
done

# Bar background and layout (sections and the tray drawer); everything else in
# shell.json stays as it is.
if [[ -f $SHELL_JSON ]]; then
  cp -- "$SHELL_JSON" "$SHELL_JSON.bak.$stamp"
  tmp="$(mktemp)"
  jq --slurpfile bar "$REPO/bar/layout.json" \
    '.bar = ((.bar // {}) + {background: $bar[0].background, layout: $bar[0].layout})' \
    "$SHELL_JSON" >"$tmp"
  cat -- "$tmp" >"$SHELL_JSON"
  rm -f -- "$tmp"
else
  jq '{bar: .}' "$REPO/bar/layout.json" >"$SHELL_JSON"
fi

omarchy-shell -q shell reloadPlugins || true

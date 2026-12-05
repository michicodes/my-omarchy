#!/usr/bin/env bash
# hyprexpo workspace overview, installed the official way with hyprpm.
# hyprpm builds the commit the plugin's hyprpm.toml pins for the running Hyprland.
# After an Omarchy update bumps Hyprland, run `hyprpm update` to rebuild it.
set -euo pipefail

URL="https://github.com/sandwichfarm/hyprexpo"

hyprpm update # fetches headers for the running Hyprland; asks for sudo
if ! hyprpm list 2>/dev/null | grep -q hyprexpo; then
  hyprpm add "$URL"
fi
hyprpm enable hyprexpo
hyprpm reload -n

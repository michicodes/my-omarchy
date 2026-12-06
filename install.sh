#!/usr/bin/env bash
# Apply these dotfiles to an Omarchy machine. Safe to run again.
#
# Run it from a terminal inside your Hyprland session: some steps ask for
# your sudo password, and hyprpm needs the running Hyprland.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STOW_PACKAGES=(hypr solaar bin theme fastfetch rgb)

step() { printf '\n\033[1;35m==>\033[0m \033[1m%s\033[0m\n' "$*"; }
warn() { printf '\033[1;33mwarning:\033[0m %s\n' "$*" >&2; }

command -v omarchy >/dev/null || { echo "This needs Omarchy (https://omarchy.org)." >&2; exit 1; }

step "Installing packages"
mapfile -t packages < <(grep -vE '^[[:space:]]*(#|$)' "$REPO/packages.txt")
omarchy pkg add "${packages[@]}"

step "Linking config files with stow"
# Move aside any real file stow would collide with (such as Omarchy's own
# default bindings.lua), so the repo's version wins and nothing is lost.
stamp="$(date +%s)"
for pkg in "${STOW_PACKAGES[@]}"; do
  while IFS= read -r -d '' src; do
    rel="${src#"$REPO/$pkg/"}"
    target="$HOME/$rel"
    if [[ -e $target && ! -L $target ]]; then
      mv -- "$target" "$target.bak.$stamp"
      echo "  backed up ~/$rel -> ~/$rel.bak.$stamp"
    fi
  done < <(find "$REPO/$pkg" -type f -print0)
done
stow --dir "$REPO" --target "$HOME" --no-folding --restow "${STOW_PACKAGES[@]}"

step "Applying Omarchy settings"
omarchy hyprland workspace layout default floating
omarchy dock visibility hidden
# No workspace numbers in the bar: switching is by swipe and overview.
omarchy plugin disable omarchy.workspaces

step "Linking shell plugins"
# Shell plugins are linked as whole folders: Omarchy rejects plugins whose
# files are symlinks, which is what stow would make.
mkdir -p "$HOME/.config/omarchy/plugins"
for plugin in "$REPO"/plugins/*/; do
  id="$(basename "$plugin")"
  ln -sfn "${plugin%/}" "$HOME/.config/omarchy/plugins/$id"
  omarchy plugin enable "$id"
done

step "Running install.d scripts"
for script in "$REPO"/install.d/*.sh; do
  echo "  -> $(basename "$script")"
  bash "$script"
done

step "Diverting the MX Master gesture button to Solaar"
# A plain button press/release (not Solaar's "Mouse Gestures", which only act on
# release); mx-gesture does the rest. Stop a running Solaar first, or it writes
# its old setting back to config.yaml. It starts again at login.
pkill -x solaar 2>/dev/null && sleep 1 || true
if solaar config "MX Master" divert-keys "Mouse Gesture Button" Diverted >/dev/null 2>&1; then
  echo "  done"
else
  warn "no MX Master found (is it connected?). Run this later:"
  warn '  solaar config "MX Master" divert-keys "Mouse Gesture Button" Diverted'
fi

if command -v hyprctl >/dev/null && hyprctl version >/dev/null 2>&1; then
  step "Reloading Hyprland"
  hyprctl reload >/dev/null
  hyprctl configerrors
fi

step "All done. Log out and back in once so Solaar and hyprexpo start at login."

#!/usr/bin/env bash
# GPU-rendered particle network (omarchy-particles) as both the live desktop
# background and the idle screensaver, replacing Omarchy's built-in text one.
#
# Installs the binary to ~/.local/bin/omarchy-particles and the particles.network
# Omarchy shell service plugin as real files (omarchy plugin validate forbids
# symlinks inside a plugin folder). The live desktop background is enabled by
# default (disable anytime with `omarchy-shell particles.network wallpaper off`).
set -euo pipefail

URL="https://github.com/michicodes/omarchy-particles"
ID="particles.network"
BIN_DEST="$HOME/.local/bin/omarchy-particles"
PLUGIN_DIR="$HOME/.config/omarchy/plugins/$ID"
CONFIG_DEST="$HOME/.config/omarchy-particles/config.toml"

ensure_cargo() {
  [[ -d "$HOME/.cargo/bin" ]] && export PATH="$HOME/.cargo/bin:$PATH"
  if ! command -v cargo >/dev/null 2>&1; then
    omarchy pkg add rust
  fi
}

if [[ -n ${OMARCHY_PARTICLES_DIR:-} ]]; then
  SRC="$OMARCHY_PARTICLES_DIR"
  if [[ ! -x "$SRC/target/release/omarchy-particles" ]]; then
    ensure_cargo
    (cd "$SRC" && cargo build --release)
  fi
else
  SRC="${XDG_CACHE_HOME:-$HOME/.cache}/omarchy-particles"
  mkdir -p "$(dirname "$SRC")"
  prev_rev=""
  if [[ -d "$SRC/.git" ]]; then
    prev_rev=$(git -C "$SRC" rev-parse HEAD)
    git -C "$SRC" pull --ff-only --quiet
  else
    git clone --depth 1 "$URL" "$SRC"
  fi
  curr_rev=$(git -C "$SRC" rev-parse HEAD)
  if [[ ! -x "$SRC/target/release/omarchy-particles" || $prev_rev != "$curr_rev" ]]; then
    ensure_cargo
    (cd "$SRC" && cargo build --release)
  fi
fi

# Atomic replace so an already-running omarchy-particles doesn't hit ETXTBSY.
mkdir -p "$(dirname "$BIN_DEST")"
install -m 0755 "$SRC/target/release/omarchy-particles" "$BIN_DEST.tmp"
mv -f "$BIN_DEST.tmp" "$BIN_DEST"

# Install plugin files (real files, no symlinks).
mkdir -p "$PLUGIN_DIR"
install -m 0644 "$SRC/plugin/manifest.json" "$PLUGIN_DIR/manifest.json"
install -m 0644 "$SRC/plugin/Service.qml" "$PLUGIN_DIR/Service.qml"
omarchy plugin validate "$PLUGIN_DIR"

# Seed default config once without overwriting user tweaks.
if [[ ! -f "$CONFIG_DEST" ]]; then
  mkdir -p "$(dirname "$CONFIG_DEST")"
  install -m 0644 "$SRC/config.example.toml" "$CONFIG_DEST"
fi

# Disable Omarchy's built-in text screensaver.
omarchy-toggle screensaver-off on

# Clean up the old QML Canvas screensaver prototype if upgrading.
LEGACY_DIR="$HOME/.config/omarchy/plugins/michi.screensaver"
if [[ -d "$LEGACY_DIR" || -L "$LEGACY_DIR" ]]; then
  omarchy plugin disable michi.screensaver >/dev/null 2>&1 || true
  rm -rf "$LEGACY_DIR"
fi
rm -rf "${XDG_STATE_HOME:-$HOME/.local/state}/michi.screensaver"

# Register, enable, and reload the plugin in Omarchy shell.
omarchy-shell -q shell rescanPlugins
omarchy plugin enable "$ID"
omarchy-shell -q shell reloadPlugins
omarchy-shell -q particles.network reload 2>/dev/null || true

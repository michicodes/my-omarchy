#!/usr/bin/env bash
# Enable and start headless OpenRGB SDK server and the theme-aware rgb
# animator (organic twin-arc Teal/Rosa twist on MSI JRAINBOW2 + dim static split
# on Kingston Fury RAM).
set -euo pipefail

if ! command -v openrgb >/dev/null 2>&1; then
  echo "  openrgb not installed; skipping RGB services"
  exit 0
fi

# Stop any older ad-hoc preview units if present.
systemctl --user stop rgb-preview.service openrgb-session.service 2>/dev/null || true

systemctl --user daemon-reload
systemctl --user enable --now openrgb-server.service rgb.service

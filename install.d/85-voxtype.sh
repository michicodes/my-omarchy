#!/usr/bin/env bash
# Dictation: load the speech model only while recording. It loads in about
# 0.3 s while you are already speaking, and otherwise holds 1.2 GB of video
# memory all day, which games need.
set -euo pipefail

if ! command -v voxtype >/dev/null; then
  echo "  voxtype is not installed; skipping"
  exit 0
fi

[[ $(voxtype config get parakeet.on_demand_loading 2>/dev/null) == true ]] && { echo "  already set"; exit 0; }
voxtype config set parakeet.on_demand_loading true
systemctl --user try-restart voxtype.service

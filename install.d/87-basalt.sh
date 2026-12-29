#!/usr/bin/env bash
# AI mode: live background and PC lighting off while a local Basalt model is loaded.
set -euo pipefail

systemctl --user daemon-reload
systemctl --user enable --now basalt-pause.service
if [[ -x "$HOME/.local/opt/basalt-ada-0.11.0-ada.4/bin/basalt" ]]; then
  systemctl --user enable --now basalt-ada.service
fi

#!/usr/bin/env bash
# AI mode: live background and PC lighting off while a local Basalt model is loaded.
set -euo pipefail

systemctl --user daemon-reload
systemctl --user enable --now basalt-pause.service

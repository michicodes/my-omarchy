#!/usr/bin/env bash
# AI mode:
#  - basalt-pause: live background and PC lighting off while a Basalt model is loaded
#  - ai-server: headless GPU server mode (stops greetd/Hyprland, keeps Basalt-Ada + dark RGB,
#    press ENTER on TTY1 or run `ai-server off` to return to the desktop)
set -euo pipefail

USER_NAME="${USER}"
USER_UID="$(id -u)"

# Keep user services (basalt-ada, rgb, basalt-pause) running with no graphical session.
if [[ "$(loginctl show-user "$USER_NAME" -p Linger --value 2>/dev/null || true)" != "yes" ]]; then
  sudo loginctl enable-linger "$USER_NAME"
fi

# Root-owned TTY helper for headless AI Server Mode.
sudo install -d -m 755 /usr/local/libexec
sudo tee /usr/local/libexec/omarchy-ai-server-tty >/dev/null <<'EOF'
#!/usr/bin/env bash
set -u
user=${1:?missing user}
uid=${2:?missing uid}
run_dir="/run/user/$uid"

# Keep PC lighting dark for the entire duration of AI Server Mode.
if [[ -d "$run_dir" ]]; then
  install -o "$uid" -g "$uid" -m 644 /dev/null "$run_dir/ai-server-mode"
  install -o "$uid" -g "$uid" -m 644 /dev/null "$run_dir/rgb-off"
fi

# Restart basalt-ada so any stale "failed" model state from desktop VRAM limits is cleared.
if [[ -S "$run_dir/bus" ]]; then
  runuser -u "$user" -- env XDG_RUNTIME_DIR="$run_dir" DBUS_SESSION_BUS_ADDRESS="unix:path=$run_dir/bus" \
    systemctl --user restart basalt-ada.service 2>/dev/null || true
fi

chvt 1 2>/dev/null || true
clear 2>/dev/null || true
# Blank & power down the display after 1 minute to protect the OLED; any key wakes it.
setterm --blank 1 --powerdown 1 2>/dev/null || true

printf '\n'
printf '  AI Server Mode active — https://basalt.michi.codes\n'
printf '  Desktop GUI and PC lighting are off (full GPU VRAM available).\n\n'
printf '  Press ENTER to return to desktop...\n'

# Block idle/sleep while in AI Server Mode and wait for ENTER on TTY1.
systemd-inhibit --what=idle:sleep --who="AI Server Mode" --why="Basalt-Ada headless GPU server" \
  -- /usr/bin/bash -c 'read -r _' || true

rm -f "$run_dir/ai-server-mode"
exec /usr/bin/systemctl start --no-block greetd.service
EOF
sudo chmod 755 /usr/local/libexec/omarchy-ai-server-tty

# System unit owning TTY1 while in AI Server Mode (Conflicts stops greetd cleanly).
sudo tee /etc/systemd/system/ai-server-tty.service >/dev/null <<EOF
[Unit]
Description=Headless AI Server Mode (TTY1 wake prompt)
Conflicts=greetd.service getty@tty1.service
After=systemd-user-sessions.service

[Service]
Type=simple
ExecStart=/usr/local/libexec/omarchy-ai-server-tty ${USER_NAME} ${USER_UID}
ExecStopPost=/usr/bin/rm -f /run/user/${USER_UID}/ai-server-mode
StandardInput=tty
StandardOutput=tty
StandardError=tty
TTYPath=/dev/tty1
TTYReset=yes
TTYVHangup=yes
TTYVTDisallocate=yes
Restart=no
EOF

# Narrow passwordless sudoers rule so `ai-server on/off` works from the launcher and SSH.
tmp_sudoers="$(mktemp)"
cat >"$tmp_sudoers" <<EOF
${USER_NAME} ALL=(root) NOPASSWD: /usr/bin/systemctl start ai-server-tty.service, /usr/bin/systemctl start --no-block ai-server-tty.service, /usr/bin/systemctl stop ai-server-tty.service, /usr/bin/systemctl start greetd.service, /usr/bin/systemctl start --no-block greetd.service
EOF
sudo visudo -cf "$tmp_sudoers" >/dev/null
sudo install -o root -g root -m 440 "$tmp_sudoers" /etc/sudoers.d/omarchy-ai-server
rm -f "$tmp_sudoers"

sudo systemctl daemon-reload

systemctl --user daemon-reload
systemctl --user enable --now basalt-pause.service
if [[ -x "$HOME/.local/opt/basalt-ada-0.11.0-ada.4/bin/basalt" ]]; then
  systemctl --user enable --now basalt-ada.service
fi

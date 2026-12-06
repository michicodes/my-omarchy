#!/usr/bin/env python3
"""Feed the michi.status bar widget: microphone state and device batteries.

Prints one JSON line whenever something changes:

  {"mic": {"muted": false, "apps": ["Google Chrome"], "voxtype": "idle"},
   "batteries": [{"name": "MX Master 4", "percent": 70, "charging": false, "kind": "mouse"}]}

- Voxtype's state streams from `voxtype status --follow --format json`.
- Mute and which apps record come from PipeWire (wpctl/pactl), re-read on
  every `pactl subscribe` source event. Apps recording a monitor (desktop
  audio capture, visualizers) don't count.
- Batteries: Logitech devices through `solaar show` (slow, so every
  <battery-interval> seconds) and Bluetooth devices that report a level to
  BlueZ.
"""

import json
import re
import shutil
import subprocess
import sys
import threading
import time

BATTERY_INTERVAL = int(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].isdigit() else 600
MAX_TEXT = 60

lock = threading.Lock()
state = {"mic": {"muted": False, "apps": [], "voxtype": ""}, "batteries": []}
last_sent = [""]


def emit():
  with lock:
    line = json.dumps(state, separators=(",", ":"))
    if line == last_sent[0]:
      return
    last_sent[0] = line
  try:
    sys.stdout.write(line + "\n")
    sys.stdout.flush()
  except BrokenPipeError:
    raise SystemExit(0)


def run(args, timeout=10):
  try:
    return subprocess.run(args, capture_output=True, text=True, timeout=timeout).stdout
  except (OSError, subprocess.TimeoutExpired):
    return ""


# ---- microphone -------------------------------------------------------------

def read_mic():
  muted = "MUTED" in run(["wpctl", "get-volume", "@DEFAULT_AUDIO_SOURCE@"], 3)
  apps = []
  try:
    sources = json.loads(run(["pactl", "-f", "json", "list", "sources"], 5) or "[]")
    monitors = {s.get("index") for s in sources if str(s.get("name", "")).endswith(".monitor")}
    outputs = json.loads(run(["pactl", "-f", "json", "list", "source-outputs"], 5) or "[]")
  except ValueError:
    sources, monitors, outputs = [], set(), []
  for out in outputs[:32]:
    if out.get("corked") or out.get("source") in monitors:
      continue
    props = out.get("properties") or {}
    name = str(props.get("application.name") or props.get("application.process.binary") or "?")[:MAX_TEXT]
    if name not in apps:
      apps.append(name)
  with lock:
    state["mic"]["muted"] = muted
    state["mic"]["apps"] = apps
  emit()


def watch_pipewire():
  while True:
    read_mic()
    try:
      proc = subprocess.Popen(["pactl", "subscribe"], stdout=subprocess.PIPE, text=True)
    except OSError:
      time.sleep(30)
      continue
    pending = threading.Event()

    def debounce():
      while proc.poll() is None:
        if pending.wait(1.0):
          time.sleep(0.25)
          pending.clear()
          read_mic()

    threading.Thread(target=debounce, daemon=True).start()
    for line in proc.stdout:
      if "source" in line or "server" in line:
        pending.set()
    time.sleep(2)


def watch_voxtype():
  if not shutil.which("voxtype"):
    return
  while True:
    try:
      proc = subprocess.Popen(["voxtype", "status", "--follow", "--format", "json"],
                              stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
      for line in proc.stdout:
        try:
          alt = str(json.loads(line).get("alt") or "")[:20]
        except (ValueError, AttributeError):
          continue
        with lock:
          state["mic"]["voxtype"] = alt
        emit()
    except OSError:
      pass
    with lock:
      state["mic"]["voxtype"] = ""
    emit()
    time.sleep(10)


# ---- batteries --------------------------------------------------------------

def solaar_batteries():
  if not shutil.which("solaar"):
    return []
  out = run(["solaar", "show"], 45)
  found, name, kind = [], None, ""
  for line in out.splitlines():
    header = re.match(r"^\s{2}\d+: (.+)$", line)
    if header:
      name, kind = header.group(1).strip()[:MAX_TEXT], ""
      continue
    kind_match = re.match(r"^\s+Kind\s*:\s*(\w+)", line)
    if kind_match and name:
      kind = kind_match.group(1).lower()
    battery = re.match(r"^\s+Battery: (\d+)%(.*)$", line)
    if battery and name:
      found.append({
        "name": name,
        "percent": max(0, min(100, int(battery.group(1)))),
        "charging": "RECHARGING" in battery.group(2).upper() or "CHARGING" in battery.group(2).upper().replace("DISCHARGING", ""),
        "kind": kind or "mouse",
      })
      name = None
  return found


def bluez_batteries():
  if not shutil.which("bluetoothctl"):
    return []
  found = []
  for line in run(["bluetoothctl", "devices", "Connected"], 5).splitlines()[:16]:
    m = re.match(r"^Device ([0-9A-F:]{17}) (.+)$", line.strip())
    if not m:
      continue
    info = run(["bluetoothctl", "info", m.group(1)], 5)
    level = re.search(r"Battery Percentage: 0x[0-9a-fA-F]+ \((\d+)\)", info)
    icon = re.search(r"Icon: (\S+)", info)
    if level:
      found.append({"name": m.group(2)[:MAX_TEXT], "percent": max(0, min(100, int(level.group(1)))),
                    "charging": False, "kind": (icon.group(1) if icon else "bluetooth")[:30]})
  return found


def watch_batteries():
  while True:
    found = solaar_batteries() + bluez_batteries()
    with lock:
      state["batteries"] = found
    emit()
    time.sleep(BATTERY_INTERVAL)


def main():
  for target in (watch_pipewire, watch_voxtype, watch_batteries):
    threading.Thread(target=target, daemon=True).start()
  # Exit with the widget: it closes our stdin.
  sys.stdin.read()


if __name__ == "__main__":
  try:
    main()
  except KeyboardInterrupt:
    pass

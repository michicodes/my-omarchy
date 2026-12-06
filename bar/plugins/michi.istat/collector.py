#!/usr/bin/env python3
"""Lightweight streaming system telemetry collector for michi.istat."""

import glob
import json
import os
import re
import signal
import subprocess
import sys
import threading
import time

HOST_RE = re.compile(r"^[A-Za-z0-9.:-]{1,64}$")
PING_TIME_RE = re.compile(r"time=([0-9]+(?:\.[0-9]+)?)\s*ms")


def clamp(val, lo, hi):
    return max(lo, min(hi, val))


def read_cpu_times():
    try:
        with open("/proc/stat", "r", encoding="utf-8") as fh:
            parts = fh.readline().split()
        if len(parts) < 8 or parts[0] != "cpu":
            return None
        nums = [int(x) for x in parts[1:9]]
        user = nums[0] + nums[1]  # user + nice
        system = nums[2] + nums[5] + nums[6]  # sys + irq + softirq
        idle = nums[3] + nums[4]  # idle + iowait
        steal = nums[7] if len(nums) > 7 else 0
        total = user + system + idle + steal
        return (user, system, total)
    except OSError:
        return None


def read_mem():
    info = {}
    try:
        with open("/proc/meminfo", "r", encoding="utf-8") as fh:
            for line in fh:
                if ":" not in line:
                    continue
                k, v = line.split(":", 1)
                parts = v.strip().split()
                if parts:
                    info[k] = int(parts[0]) * 1024
    except OSError:
        return (0.0, 0.0, 0.0)
    total = info.get("MemTotal", 0)
    avail = info.get("MemAvailable", info.get("MemFree", 0))
    used = max(0, total - avail)
    gib = 1024.0 ** 3
    return (used / gib, avail / gib, total / gib)


def read_disk(path):
    try:
        st = os.statvfs(path)
        total = st.f_blocks * st.f_frsize
        free = st.f_bavail * st.f_frsize
        used = max(0, total - (st.f_bfree * st.f_frsize))
        gb = 1000.0 ** 3  # Match macOS / df decimal GB readability
        return (used / gb, free / gb, total / gb)
    except OSError:
        return (0.0, 0.0, 0.0)


def read_net_bytes():
    rx_total = 0
    tx_total = 0
    active_iface = ""
    best_bytes = -1
    try:
        with open("/proc/net/dev", "r", encoding="utf-8") as fh:
            for line in fh.readlines()[2:]:
                if ":" not in line:
                    continue
                iface, rest = line.split(":", 1)
                iface = iface.strip()
                if iface == "lo" or iface.startswith(("docker", "br-", "veth", "virbr", "tailscale")):
                    continue
                cols = rest.split()
                if len(cols) < 10:
                    continue
                rx = int(cols[0])
                tx = int(cols[8])
                rx_total += rx
                tx_total += tx
                if rx + tx > best_bytes:
                    best_bytes = rx + tx
                    active_iface = iface
    except OSError:
        pass
    return (rx_total, tx_total, active_iface)


def find_hwmon_paths():
    cpu_temp = None
    cpu_power = None
    for hw in sorted(glob.glob("/sys/class/hwmon/hwmon*")):
        try:
            with open(os.path.join(hw, "name"), "r", encoding="utf-8") as fh:
                name = fh.read().strip()
        except OSError:
            continue
        if name in ("k10temp", "coretemp", "zenpower") and cpu_temp is None:
            cand = os.path.join(hw, "temp1_input")
            if os.path.exists(cand):
                cpu_temp = cand
        if name in ("amdgpu", "k10temp", "zenpower", "corsaircpro") and cpu_power is None:
            for p in ("power1_input", "power1_average"):
                cand = os.path.join(hw, p)
                if os.path.exists(cand):
                    cpu_power = cand
                    break
    return (cpu_temp, cpu_power)


def read_int_file(path):
    if not path:
        return None
    try:
        with open(path, "r", encoding="utf-8") as fh:
            return int(fh.read().strip())
    except (OSError, ValueError):
        return None


def read_board_fans():
    """Motherboard fans (nct6687 and friends): label, rpm and duty %, spinning first.

    Fans that report 0 rpm with no header connected are left out.
    """
    fans = []
    base = "/sys/class/hwmon"
    try:
        entries = sorted(os.listdir(base))
    except OSError:
        return fans
    for entry in entries:
        path = os.path.join(base, entry)
        try:
            with open(os.path.join(path, "name")) as fh:
                name = fh.read().strip()
        except OSError:
            continue
        if not name.startswith(("nct", "it87", "asus", "f71", "w83")):
            continue
        for idx in range(1, 13):
            rpm = read_int_file(os.path.join(path, "fan%d_input" % idx))
            if rpm is None or rpm <= 0:
                continue
            label = ""
            try:
                with open(os.path.join(path, "fan%d_label" % idx)) as fh:
                    label = fh.read().strip()[:40]
            except OSError:
                label = "Fan %d" % idx
            pwm = read_int_file(os.path.join(path, "pwm%d" % idx))
            pct = int(round(clamp(pwm / 255.0 * 100.0, 0.0, 100.0))) if pwm is not None else None
            fans.append({"label": label, "rpm": int(rpm), "pct": pct})
    return fans


def read_nvidia():
    try:
        out = subprocess.check_output(
            [
                "nvidia-smi",
                "--query-gpu=utilization.gpu,memory.used,memory.total,power.draw,temperature.gpu,fan.speed,name",
                "--format=csv,noheader,nounits",
            ],
            stderr=subprocess.DEVNULL,
            timeout=1.5,
            text=True,
        ).strip()
        if not out:
            return None
        line = out.splitlines()[0]
        parts = [p.strip() for p in line.split(",")]
        if len(parts) < 6:
            return None

        def fnum(s):
            try:
                return float(s)
            except ValueError:
                return 0.0

        return {
            "util": clamp(fnum(parts[0]), 0.0, 100.0),
            "vramUsedGb": fnum(parts[1]) / 1024.0,
            "vramTotalGb": fnum(parts[2]) / 1024.0,
            "powerW": fnum(parts[3]),
            "tempC": fnum(parts[4]),
            "fanPct": int(round(fnum(parts[5]))),
            "name": parts[6] if len(parts) > 6 else "NVIDIA GPU",
        }
    except (OSError, subprocess.SubprocessError):
        return None


class EnergyMeter:
    """Integrates measured watts into Wh per local day, kept across restarts.

    Only time this collector runs is counted (the desktop session), which is
    when the PC draws real power anyway. Days older than ~2 months are dropped.
    """

    def __init__(self, path):
        self.path = path
        self.days = {}
        self.last_save = 0.0
        self.last_tick = None
        try:
            with open(path, "r", encoding="utf-8") as fh:
                data = json.load(fh)
            if isinstance(data, dict) and isinstance(data.get("days"), dict):
                self.days = {k: float(v) for k, v in data["days"].items()
                             if isinstance(k, str) and len(k) == 10 and isinstance(v, (int, float)) and 0 <= v < 1e6}
        except (OSError, ValueError, TypeError):
            pass

    def add(self, watts):
        now = time.monotonic()
        if self.last_tick is not None:
            dt = min(now - self.last_tick, 30.0)  # suspend/hiccups don't count
            day = time.strftime("%Y-%m-%d")
            self.days[day] = self.days.get(day, 0.0) + max(0.0, watts) * dt / 3600.0
        self.last_tick = now
        if now - self.last_save > 60:
            self.save()

    def save(self):
        self.last_save = time.monotonic()
        keep = sorted(self.days)[-62:]
        self.days = {k: self.days[k] for k in keep}
        try:
            os.makedirs(os.path.dirname(self.path), exist_ok=True)
            tmp = self.path + ".tmp"
            with open(tmp, "w", encoding="utf-8") as fh:
                json.dump({"days": {k: round(v, 3) for k, v in self.days.items()}}, fh)
            os.replace(tmp, self.path)
        except OSError:
            pass

    def summary(self):
        today = time.strftime("%Y-%m-%d")
        month = today[:7]
        month_wh = sum(v for k, v in self.days.items() if k.startswith(month))
        lt = time.localtime()
        elapsed_days = (lt.tm_mday - 1) + (lt.tm_hour * 3600 + lt.tm_min * 60 + lt.tm_sec) / 86400.0
        next_month = (lt.tm_year + (lt.tm_mon == 12), lt.tm_mon % 12 + 1)
        days_in_month = (time.mktime((next_month[0], next_month[1], 1, 0, 0, 0, 0, 0, -1))
                         - time.mktime((lt.tm_year, lt.tm_mon, 1, 0, 0, 0, 0, 0, -1))) / 86400.0
        # Project over the days actually tracked this month (tracking may have
        # started mid-month), and only once there are two days to go on.
        tracked = sorted(k for k in self.days if k.startswith(month))
        first_day = int(tracked[0][8:10]) if tracked else lt.tm_mday
        tracked_days = elapsed_days - (first_day - 1)
        projected = (month_wh / tracked_days * (round(days_in_month) - first_day + 1) + 0.0) if tracked_days >= 2 else -1
        return round(self.days.get(today, 0.0), 2), round(month_wh, 2), round(projected, 1)


def main():
    interval = 2.0
    extra_watts = 0.0
    ping_host = "1.1.1.1"
    disk_path = "/"

    if len(sys.argv) > 1:
        try:
            interval = clamp(float(sys.argv[1]), 1.0, 10.0)
        except ValueError:
            pass
    if len(sys.argv) > 2 and HOST_RE.match(sys.argv[2]):
        ping_host = sys.argv[2]
    if len(sys.argv) > 3 and os.path.isdir(sys.argv[3]):
        disk_path = sys.argv[3]
    if len(sys.argv) > 4:
        try:
            extra_watts = clamp(float(sys.argv[4]), 0.0, 1000.0)
        except ValueError:
            pass

    cache_home = os.environ.get("XDG_CACHE_HOME") or os.path.join(os.path.expanduser("~"), ".cache")
    meter = EnergyMeter(os.path.join(cache_home, "michi-istat", "energy.json"))

    stop_event = threading.Event()

    def handle_sig(_signum, _frame):
        stop_event.set()

    signal.signal(signal.SIGTERM, handle_sig)
    signal.signal(signal.SIGINT, handle_sig)

    ping_state = {"ms": -1.0, "ok": False}

    def ping_loop():
        while not stop_event.is_set():
            try:
                out = subprocess.check_output(
                    ["ping", "-n", "-c", "1", "-W", "2", ping_host],
                    stderr=subprocess.DEVNULL,
                    timeout=3.0,
                    text=True,
                )
                m = PING_TIME_RE.search(out)
                if m:
                    ping_state["ms"] = float(m.group(1))
                    ping_state["ok"] = True
                else:
                    ping_state["ms"] = -1.0
                    ping_state["ok"] = False
            except (OSError, subprocess.SubprocessError):
                ping_state["ms"] = -1.0
                ping_state["ok"] = False
            stop_event.wait(8.0)

    t = threading.Thread(target=ping_loop, daemon=True)
    t.start()

    cpu_temp_path, cpu_power_path = find_hwmon_paths()
    prev_cpu = read_cpu_times()
    prev_net = read_net_bytes()
    prev_time = time.monotonic()

    # Brief 120ms warmup so the very first emitted frame has real CPU & net deltas
    time.sleep(0.12)

    while not stop_event.is_set():
        now = time.monotonic()
        dt = max(0.05, now - prev_time)

        cur_cpu = read_cpu_times()
        cpu_user = 0.0
        cpu_sys = 0.0
        if prev_cpu and cur_cpu:
            du = max(0, cur_cpu[0] - prev_cpu[0])
            ds = max(0, cur_cpu[1] - prev_cpu[1])
            dtot = max(1, cur_cpu[2] - prev_cpu[2])
            cpu_user = clamp((du / dtot) * 100.0, 0.0, 100.0)
            cpu_sys = clamp((ds / dtot) * 100.0, 0.0, 100.0)
        prev_cpu = cur_cpu

        cur_net = read_net_bytes()
        rx_bps = max(0.0, (cur_net[0] - prev_net[0]) / dt)
        tx_bps = max(0.0, (cur_net[1] - prev_net[1]) / dt)
        iface = cur_net[2]
        prev_net = cur_net
        prev_time = now

        mem_used, mem_avail, mem_total = read_mem()
        disk_used, disk_free, disk_total = read_disk(disk_path)

        cpu_temp_raw = read_int_file(cpu_temp_path)
        cpu_temp = (cpu_temp_raw / 1000.0) if cpu_temp_raw is not None else 0.0
        cpu_power_raw = read_int_file(cpu_power_path)
        cpu_power_w = (cpu_power_raw / 1_000_000.0) if cpu_power_raw is not None else 0.0

        gpu = read_nvidia() or {
            "util": 0.0,
            "vramUsedGb": 0.0,
            "vramTotalGb": 0.0,
            "powerW": 0.0,
            "tempC": 0.0,
            "fanPct": 0,
            "name": "",
        }

        board_fans = read_board_fans()
        measured_w = cpu_power_w + gpu["powerW"] + extra_watts
        meter.add(measured_w)
        energy_today_wh, energy_month_wh, energy_projected_wh = meter.summary()
        payload = {
            "pingOk": ping_state["ok"],
            "pingMs": round(ping_state["ms"], 1) if ping_state["ok"] else -1,
            "rxBps": round(rx_bps, 1),
            "txBps": round(tx_bps, 1),
            "iface": iface,
            "cpuUser": round(cpu_user, 1),
            "cpuSys": round(cpu_sys, 1),
            "cpuTotal": round(clamp(cpu_user + cpu_sys, 0.0, 100.0), 1),
            "cpuTempC": round(cpu_temp, 1),
            "cpuPowerW": round(cpu_power_w, 1),
            "gpuUtil": round(gpu["util"], 1),
            "gpuVramUsed": round(gpu["vramUsedGb"], 2),
            "gpuVramTotal": round(gpu["vramTotalGb"], 2),
            "gpuPowerW": round(gpu["powerW"], 1),
            "gpuTempC": round(gpu["tempC"], 1),
            "gpuFanPct": gpu["fanPct"],
            "fans": board_fans,
            "gpuName": gpu["name"],
            "totalPowerW": round(cpu_power_w + gpu["powerW"], 1),
            "extraW": extra_watts,
            "energyTodayWh": energy_today_wh,
            "energyMonthWh": energy_month_wh,
            "energyMonthProjectedWh": energy_projected_wh,
            "memUsedGb": round(mem_used, 2),
            "memAvailGb": round(mem_avail, 2),
            "memTotalGb": round(mem_total, 2),
            "diskUsedGb": round(disk_used, 2),
            "diskFreeGb": round(disk_free, 2),
            "diskTotalGb": round(disk_total, 2),
        }

        try:
            sys.stdout.write(json.dumps(payload, separators=(",", ":")) + "\n")
            sys.stdout.flush()
        except BrokenPipeError:
            break

        stop_event.wait(interval)
    meter.save()


if __name__ == "__main__":
    main()

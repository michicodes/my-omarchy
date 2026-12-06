#!/usr/bin/env python3
"""Feed the michi.agents-inline bar widget from the CodexBar CLI.

Every <interval> seconds this prints one JSON line on stdout:

  {"ts": <ms>, "available": true, "currency": "EUR", "fxRate": 0.92,
   "providers": {"claude": {...}, "codex": {...}, "antigravity": {...}},
   "cost": {"claude": {"today": 14.9, "last30": 52.9}, ...}}

A newline on stdin (or SIGUSR1) forces an immediate refresh.

Each `codexbar` call runs in its own process group and is killed as a group on
timeout: codexbar shells out to `agy -p /usage`, which hangs while Antigravity
is signed out, and would otherwise be left behind. For the same reason
Antigravity is only asked once `agy` has a sign-in (keyring or token file).
"""

import json
import os
import re
import urllib.request
import select
import shutil
import signal
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

USAGE_TIMEOUT = 45
CACHE_DIR = Path(os.environ.get("XDG_CACHE_HOME") or (Path.home() / ".cache")) / "michi-agents-inline"
# Antigravity keeps conversations per agy data dir: the standalone CLI's, the
# IDE's, and each one T3 Code runs agy with. codexbar only reads
# $HOME/.gemini/antigravity-cli/conversations, so it is pointed at a home of
# our own whose conversations dir links to every one of them.
AGY_CONVERSATION_GLOBS = (
  ".gemini/antigravity-cli/conversations",
  ".gemini/antigravity/conversations",
  ".t3/userdata/providers/antigravity/*/antigravity-acp/conversations",
)
ECB_URL = "https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml"
FX_MAX_AGE = 12 * 3600
COST_TIMEOUT = 30
WINDOW_KEYS = ("primary", "secondary", "tertiary")
MAX_TEXT = 160
# Providers whose windows are quota pools named by model family rather than by
# length (Antigravity: "Gemini Models", "Claude and GPT"): tag them by name.
NAMED_POOLS = {"antigravity", "gemini"}
FILLER_WORDS = {"and", "models", "model", "the", "&", "+"}


def clip(value, limit=MAX_TEXT):
  return str(value or "")[:limit]


def num(value):
  try:
    out = float(value)
  except (TypeError, ValueError):
    return None
  return out if out == out and abs(out) < 1e12 else None


def run_json(args, timeout, env=None):
  try:
    proc = subprocess.Popen(
      args, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL,
      start_new_session=True, cwd="/tmp", env=env,
    )
  except OSError as exc:
    return None, str(exc)
  try:
    out, _ = proc.communicate(timeout=timeout)
  except subprocess.TimeoutExpired:
    try:
      os.killpg(proc.pid, signal.SIGKILL)
    except OSError:
      pass
    proc.communicate()
    return None, "timeout"
  if len(out) > 4_000_000:
    return None, "oversized"
  try:
    return json.loads(out.decode("utf-8", "replace")), ""
  except ValueError:
    return None, "unparseable"


def agy_signed_in():
  if shutil.which("secret-tool"):
    try:
      rc = subprocess.run(
        ["secret-tool", "lookup", "service", "gemini", "username", "antigravity"],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3,
      ).returncode
      if rc == 0:
        return True
    except (OSError, subprocess.TimeoutExpired):
      pass
  root = Path(os.environ.get("AGY_DIR") or (Path.home() / ".gemini" / "antigravity-cli"))
  return (root / "antigravity-oauth-token").is_file()


def agy_cost_home():
  """Refresh the merged Antigravity conversations dir; return its HOME."""
  home = CACHE_DIR / "agy-home"
  target = home / ".gemini" / "antigravity-cli" / "conversations"
  try:
    target.mkdir(parents=True, exist_ok=True)
    wanted = {}
    for pattern in AGY_CONVERSATION_GLOBS:
      for folder in Path.home().glob(pattern):
        if not folder.is_dir() or folder.resolve() == target.resolve():
          continue
        for db in folder.iterdir():
          if db.is_file() and re.fullmatch(r"[A-Za-z0-9-]{8,80}\.db", db.name):
            wanted.setdefault(db.name, db)
    for link in target.iterdir():
      if link.name not in wanted or not link.is_symlink() or Path(os.readlink(link)) != wanted[link.name]:
        link.unlink()
    for name, src in wanted.items():
      link = target / name
      if not link.is_symlink():
        link.symlink_to(src)
  except OSError:
    return None
  return home


def usd_to_eur_rate():
  """EUR per USD from the ECB daily reference rate, cached for 12 hours."""
  cache = CACHE_DIR / "fx.json"
  cached = None
  try:
    cached = json.loads(cache.read_text())
    if time.time() - float(cached.get("fetched", 0)) < FX_MAX_AGE and num(cached.get("usdPerEur")):
      return 1.0 / float(cached["usdPerEur"]), clip(cached.get("date"), 12)
  except (OSError, ValueError, TypeError, AttributeError):
    cached = None
  try:
    req = urllib.request.Request(ECB_URL, headers={"User-Agent": "omarchy-bar-widget"})
    with urllib.request.urlopen(req, timeout=10) as resp:
      body = resp.read(200_000).decode("utf-8", "replace")
    rate = re.search(r"currency=['\"]USD['\"]\s+rate=['\"]([0-9.]+)['\"]", body)
    day = re.search(r"time=['\"](\d{4}-\d{2}-\d{2})['\"]", body)
    usd_per_eur = num(rate.group(1)) if rate else None
    if usd_per_eur and 0.2 < usd_per_eur < 5:
      CACHE_DIR.mkdir(parents=True, exist_ok=True)
      cache.write_text(json.dumps({"usdPerEur": usd_per_eur, "date": day.group(1) if day else "", "fetched": time.time()}))
      return 1.0 / usd_per_eur, day.group(1) if day else ""
  except (OSError, ValueError):
    pass
  if cached and num(cached.get("usdPerEur")):
    return 1.0 / float(cached["usdPerEur"]), clip(cached.get("date"), 12)
  return None, ""


def window_tag(window, label):
  minutes = num(window.get("windowMinutes"))
  if minutes:
    if minutes >= 10000:
      return "W"
    if minutes >= 1440:
      return "%dd" % round(minutes / 1440)
    if minutes >= 60:
      return "%dh" % round(minutes / 60)
    return "%dm" % round(minutes)
  word = "".join(ch for ch in str(label or "") if ch.isalnum())
  return word[:3] or "·"


def pool_tag(label):
  words = [w for w in str(label or "").replace("/", " ").split() if w.lower() not in FILLER_WORDS]
  return "".join(w[0].upper() for w in words if w[0].isalnum())[:3] or "·"


def valid_reset(value):
  text = clip(value, 40)
  # A zero epoch means "no reset scheduled", not 1970.
  return "" if not text or text.startswith(("1970", "0001")) else text


# codexbar's pace stages, folded into the three the bar colors by.
STAGE_STATE = {
  "farBehind": "reserve", "behind": "reserve",
  "slightlyBehind": "onPace", "onTrack": "onPace",
  "slightlyAhead": "over", "ahead": "over", "farAhead": "over",
}


def window_pace(pct, window, given):
  """Pace of one window: (state, expected %, summary).

  state is "reserve" (well under pace), "onPace" (close to the even-spend
  line, still lasting) or "over" (spending faster than the window allows),
  or "" when the window is idle or its length/reset is unknown. codexbar's
  own pace is used when it has one; otherwise it is the elapsed share of the
  window against the share used.
  """
  given = given if isinstance(given, dict) else {}
  state = STAGE_STATE.get(str(given.get("stage") or ""), "")
  expected = num(given.get("expectedUsedPercent"))
  summary = clip(given.get("summary"))
  if expected is None:
    minutes = num(window.get("windowMinutes"))
    reset = valid_reset(window.get("resetsAt"))
    if minutes and reset:
      try:
        from datetime import datetime, timezone
        remaining = (datetime.fromisoformat(reset.replace("Z", "+00:00")) - datetime.now(timezone.utc)).total_seconds() / 60
        expected = max(0.0, min(100.0, (1 - remaining / minutes) * 100))
      except ValueError:
        expected = None
  if not state and expected is not None and pct > 0:
    delta = pct - expected
    state = "over" if delta > 3 else ("onPace" if delta >= -10 else "reserve")
  if not summary and expected is not None and pct > 0:
    delta = round(pct - expected)
    summary = ("%d%% in reserve" % -delta if delta < 0 else ("%d%% in deficit" % delta if delta > 0 else "On pace")) \
      + " | Expected %d%% used" % round(expected)
  return state, expected, summary


def parse_usage(provider, payload, err):
  entry = {"id": provider, "ok": False, "error": err, "plan": "", "windows": [], "status": None}
  row = payload[0] if isinstance(payload, list) and payload and isinstance(payload[0], dict) else None
  if row is None:
    return entry
  if isinstance(row.get("error"), dict):
    entry["error"] = clip(row["error"].get("message"))
  status = row.get("status")
  if isinstance(status, dict):
    entry["status"] = {
      "indicator": clip(status.get("indicator"), 20),
      "description": clip(status.get("description")),
    }
  usage = row.get("usage")
  if not isinstance(usage, dict):
    return entry
  labels = row.get("rateWindowLabels") if isinstance(row.get("rateWindowLabels"), dict) else {}
  pace = row.get("pace") if isinstance(row.get("pace"), dict) else {}
  entry["plan"] = clip(usage.get("loginMethod") or (usage.get("identity") or {}).get("loginMethod"), 40)
  for key in WINDOW_KEYS:
    window = usage.get(key)
    if not isinstance(window, dict):
      continue
    pct = num(window.get("usedPercent"))
    if pct is None:
      continue
    label = clip(labels.get(key) or window.get("label") or key, 40)
    state, expected, summary = window_pace(pct, window, pace.get(key))
    entry["windows"].append({
      "key": key,
      "label": label,
      "tag": pool_tag(label) if provider in NAMED_POOLS else window_tag(window, label),
      "percent": max(0.0, min(100.0, pct)),
      "resetsAt": valid_reset(window.get("resetsAt")),
      "pace": summary,
      "paceState": state,
      "expected": expected,
    })
  # Some providers (Antigravity) report every quota pool as extra windows,
  # with primary/secondary only repeating two of them: prefer the full set,
  # pools in use first so the bar's two lines show what is being spent.
  extras = usage.get("extraRateWindows")
  if isinstance(extras, list) and extras:
    pooled = []
    for extra in extras[:8]:
      if not isinstance(extra, dict) or not isinstance(extra.get("window"), dict):
        continue
      window = extra["window"]
      pct = num(window.get("usedPercent"))
      if pct is None:
        continue
      title = clip(extra.get("title"), 40)
      pool = title.rsplit(" ", 1)[0] if " " in title else title
      state, expected, summary = window_pace(pct, window, None)
      pooled.append({
        "key": clip(extra.get("id"), 60),
        "label": title,
        "tag": pool_tag(pool) + window_tag(window, title),
        "percent": max(0.0, min(100.0, pct)),
        "resetsAt": valid_reset(window.get("resetsAt")),
        "pace": summary,
        "paceState": state,
        "expected": expected,
      })
    if pooled:
      pooled.sort(key=lambda w: 0 if w["percent"] > 0 else 1)
      entry["windows"] = pooled
  entry["ok"] = bool(entry["windows"])
  if entry["ok"]:
    entry["error"] = ""
  return entry


def parse_cost(payload):
  row = payload[0] if isinstance(payload, list) and payload and isinstance(payload[0], dict) else None
  if row is None:
    return None
  today = num(row.get("sessionCostUSD"))
  last30 = num(row.get("last30DaysCostUSD"))
  if today is None and last30 is None:
    return None
  return {"today": today or 0.0, "last30": last30 or 0.0}


def collect(providers, currency):
  jobs = {}
  with ThreadPoolExecutor(max_workers=8) as pool:
    for provider in providers:
      cost_env = None
      if provider == "antigravity":
        home = agy_cost_home()
        if home is not None:
          cost_env = dict(os.environ, HOME=str(home))
      # Spend comes from local logs, so it is counted even while signed out.
      jobs[("cost", provider)] = pool.submit(
        run_json, ["codexbar", "cost", "--provider", provider, "--json", "--days", "30"], COST_TIMEOUT, cost_env)
      if provider == "antigravity" and not agy_signed_in():
        continue
      jobs[("usage", provider)] = pool.submit(
        run_json, ["codexbar", "usage", "--provider", provider, "--json", "--status", "--no-color"], USAGE_TIMEOUT)
    fx_job = pool.submit(usd_to_eur_rate) if currency == "EUR" else None
    results = {key: job.result() for key, job in jobs.items()}
    factor, fx_date = fx_job.result() if fx_job else (None, "")

  out = {"ts": int(time.time() * 1000), "available": True, "providers": {}, "cost": {},
         "currency": "EUR" if factor else "USD", "fxRate": factor or 1.0, "fxDate": fx_date}
  factor = factor or 1.0
  for provider in providers:
    cost = parse_cost(results[("cost", provider)][0])
    if cost is not None:
      out["cost"][provider] = {"today": cost["today"] * factor, "last30": cost["last30"] * factor}
    if ("usage", provider) not in results:
      out["providers"][provider] = {"id": provider, "ok": False, "signedOut": True,
                                    "error": "Not signed in", "plan": "", "windows": [], "status": None}
      continue
    payload, err = results[("usage", provider)]
    out["providers"][provider] = parse_usage(provider, payload, err)
  return out


def emit(record):
  try:
    sys.stdout.write(json.dumps(record, separators=(",", ":")) + "\n")
    sys.stdout.flush()
  except BrokenPipeError:
    os._exit(0)  # widget went away


def main():
  interval = max(60, int(sys.argv[1])) if len(sys.argv) > 1 and sys.argv[1].isdigit() else 180
  providers = [p for p in (sys.argv[2].split(",") if len(sys.argv) > 2 else ["claude", "codex", "antigravity"])
               if p.replace("-", "").isalnum()][:8]
  currency = "USD" if len(sys.argv) > 3 and sys.argv[3].upper() == "USD" else "EUR"

  if not shutil.which("codexbar"):
    emit({"ts": int(time.time() * 1000), "available": False, "providers": {}, "cost": {}})
    # Stay alive so the widget doesn't respawn us in a loop.
    signal.pause()

  wake = {"now": False}
  signal.signal(signal.SIGUSR1, lambda *_: wake.update(now=True))

  while True:
    started = time.monotonic()
    emit(collect(providers, currency))
    # Cycles start every <interval> seconds; a slow provider shortens the wait.
    deadline = started + interval
    while time.monotonic() < deadline and not wake["now"]:
      try:
        ready, _, _ = select.select([sys.stdin], [], [], min(5.0, max(0.0, deadline - time.monotonic())))
      except InterruptedError:
        continue
      if ready:
        line = sys.stdin.readline()
        if line == "":
          return  # widget went away
        break
    wake["now"] = False


if __name__ == "__main__":
  try:
    main()
  except KeyboardInterrupt:
    pass

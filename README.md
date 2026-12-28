<img src="assets/icon.svg" width="64" height="64" alt="">

# my-omarchy

Dotfiles on top of [Omarchy](https://omarchy.org): floating windows, snap zones,
mouse gestures and a teal theme. Only overrides, never Omarchy's own defaults.

Built against **Omarchy 4.6 / Hyprland 0.57.2**.

## Changes from stock Omarchy

### Windows and workspaces
- Floating layout on every workspace, with titlebars. No gaps or borders;
  unfocused windows are dimmed.
- Four workspaces. Workspace switching slides sideways; `Super + 1…0` are
  unbound and the bar shows no workspace numbers.
- Workspace 4 belongs to games: they open there full screen, and other windows
  stay on 1 to 3 while one runs.
- Dock hidden until hovered.

### Snap zones
[Floating Snap Zones](https://github.com/austinwilkerson/omarchy-zones), pinned
and [patched](patches/omarchy-zones.patch): a "Dice five" layout (50 % center,
four corners), a hidden dock no longer shrinks the snap area, and minimized
windows no longer break snapping.

```
┌──────┬────────────────┬──────┐
│  tl  │                │  tr  │
├──────┤     center     ├──────┤
│  bl  │                │  br  │
└──────┴────────────────┴──────┘
```

### Keyboard
| Keys                    | Action                                    |
| ----------------------- | ----------------------------------------- |
| `Ctrl Alt Return`       | window full screen (again: restore)       |
| `Ctrl Alt ←` / `→`      | left third / right two-thirds             |
| `Ctrl Alt ↑` / `↓`      | left half / right half                    |
| `Ctrl Alt Shift ←` / `→` | move window to previous / next workspace   |
| `Ctrl Alt 1…4`          | move window to that workspace             |
| `Super` as `Cmd`        | app shortcuts send the `Ctrl` chord: `W` `T` `N` `Z` `F` `S` `O` `P` `R` `L`, `Shift T` `Shift N` `Shift Z` (terminals: `Ctrl Shift`, or nothing for undo, save…) |
| `Super ←→` / `↑↓`       | line start/end, document start/end (`Shift` selects) |
| `Super Q` / `H`         | close window / minimize                   |
| `Super Tab`             | window switcher with live previews ([omarchy-switcher](https://github.com/michicodes/omarchy-switcher)); `Super Q` in it closes the selected window |
| `Super Ctrl F`          | full screen                               |
| `Super +` / `-` / `0`   | browser zoom in / out / reset (monitor scaling: `Super Alt -` down) |
| `Ctrl Super Q` (🔒 key) | screensaver, locks on the first input     |
| `Super Shift E` / `C`   | mail / calendar (`Super Shift Alt E`: new email) |
| `Super Shift 3`         | screenshot, whole screen                  |
| `Super Shift 4`         | screenshot, region or window              |
| `Super Shift 5`         | capture menu                              |
| add `Ctrl` (3 or 4)     | screenshot to clipboard only              |

Layout: German (Mac).

### MX Master gestures
[Solaar](https://github.com/pwr-Solaar/Solaar) (run via `solaar.service` and
[`solaar-run`](bin/.local/bin/solaar-run) to keep key diversion applied across
wake-ups and host switches) passes the gesture button to
[`mx-gesture`](bin/.local/bin/mx-gesture), which acts on the swipe, not on
release.

| Gesture                       | Action                       |
| ----------------------------- | ---------------------------- |
| hold + swipe right / left     | previous / next workspace    |
| click, or hold + swipe up     | workspace overview (2×2)     |

The overview is [hyprexpo](https://github.com/sandwichfarm/hyprexpo), installed with `hyprpm`.

### Theme: michi.codes
Tokyo Night with teal `#29B7B3` as accent and Rosa `#F74F9E` as secondary
([`colors.toml`](themes/michi.codes/colors.toml)). The static wallpaper is a
still of the particle network, drawn at the screen's native size by
[`tools/field.py`](tools/field.py) (the lock screen shows it blurred, and it
serves as fallback when the live background is toggled off).
T3 Code gets a matching `michi-codes` theme, rendered from the palette by an
Omarchy [template](theme/.config/omarchy/themed/michi-t3code.json.tpl) and
[theme-set hook](theme/.config/omarchy/hooks/theme-set.d/michi-t3code); other
themes put T3 Code back on Omarchy's.

### Logo, fastfetch, live background & screensaver
- [`assets/logo.svg`](assets/logo.svg), drawn by [`tools/network.py`](tools/network.py).
- fastfetch and Omarchy's About show it as an image (kitty graphics, Ghostty).
- Live desktop background and screensaver are powered by
  [omarchy-particles](https://github.com/michicodes/omarchy-particles) (Rust +
  `wgpu` + `wlr-layer-shell`), installed by
  [`install.d/40-particles.sh`](install.d/40-particles.sh) as the
  `particles.network` shell service plugin:
  - Animated, clickable live desktop background on the `bottom` layer (enabled
    by default, ~0 % CPU when occluded, follows the active Omarchy theme accent).
  - Replaces Omarchy's text screensaver on idle with the same timeout,
    inhibitors, and zero-flash lock handoff on `Ctrl Super Q`.
  - Controlled via `omarchy-shell particles.network` (`show`, `lock`, `hide`,
    `wallpaper on|off|toggle`, `reload`, `state`) and configured in
    `~/.config/omarchy-particles/config.toml`.

### Menu bar
A Mac-style menu bar (iStat Menus look) built from five shell plugins in
[`bar/plugins/`](bar/plugins), with the layout in [`bar/layout.json`](bar/layout.json)
(right section; Bluetooth, network, audio, snap zones etc. live in the tray
drawer `<`). Installed by [`install.d/60-bar.sh`](install.d/60-bar.sh), which
links the plugin folders, so edits in the repo show up on the bar live.

```
< 🎙  ✳ 5h 26% in 4h 7m   ⋀ G5h 16% …   € 42.69 today   ●     ↑ 1.1 KB/s  [cpu][gpu]  9.7 GB  104 GB  C 43°  55W  ⚡ €0.21 today  -1° ◐  18:33  SU
      W 64% in 10h 27m     GW 19% …     78.15 30d     19ms  ↓ 2.5 KB/s              52.2 GB 201 GB  G 40°  35%     €3.40 month  93%         6
```

All blocks share one rhythm: 8.5 px padding a side (17 px between blocks, as
Omarchy pads its own text widgets) and 5 px between an icon and its text.
Colors: teal = theme accent, rosa = the theme's `magenta`.

| Plugin | Shows | Data |
| --- | --- | --- |
| [`michi.status`](bar/plugins/michi.status) | Mic: red with a pulsing dot while dictating (Voxtype), teal while transcribing, rosa while an app records, dimmed when muted (click toggles mute). Device batteries at ≤ 20 %. Hidden otherwise. | `voxtype status --follow`, PipeWire (`wpctl`, `pactl subscribe`), `solaar show` every 10 min, BlueZ |
| [`michi.agents-inline`](bar/plugins/michi.agents-inline) | Claude and Antigravity limits (5 h / weekly; Antigravity's Gemini and Claude/GPT pools), colored by pace: rosa = over pace, teal = on pace, default = in reserve. Status-page incident dot on the icon. Spend today / 30 days in €. Click: details card; right-click: refresh; middle-click: Omarchy's Agents panel. Codex appears once `codex login` is done. | [CodexBar CLI](https://github.com/steipete/CodexBar) (`codexbar usage`, `codexbar cost`) every 3 min via [`codexbar-feed.py`](bar/plugins/michi.agents-inline/codexbar-feed.py); `omarchy.agents` snapshots as fallback |
| [`michi.istat`](bar/plugins/michi.istat) | Ping, network ↑/↓, CPU and GPU history graphs, RAM used/available, disk used/free, CPU/GPU temperatures, power (CPU + GPU W) over CPU fan %, electricity cost today / this month. Click: details card (all fans, kWh, month projection); right-click: btop. | [`collector.py`](bar/plugins/michi.istat/collector.py) every 2 s: `/proc`, hwmon (`k10temp`, `amdgpu` PPT, `nct6687` fans), `nvidia-smi`, `ping` |
| [`michi.weather`](bar/plugins/michi.weather) | Temperature over humidity and the moon phase; click opens Omarchy's forecast. | Clone of `omarchy.weather` with a compact bar face |
| [`michi.calendar-badge`](bar/plugins/michi.calendar-badge) | Weekday / day badge; click opens the calendar. | — |

Notes:
- **Antigravity spend** counts conversations from the standalone `agy` and the
  ones T3 Code runs: the feed links both into
  `~/.cache/michi-agents-inline/agy-home/` (read-only links) and points
  `codexbar cost` at it.
- **Euro**: CodexBar reports USD; the feed converts at the ECB daily reference
  rate (fetched at most every 12 h, cached in `~/.cache/michi-agents-inline/fx.json`).
  `"currency": "USD"` on the widget switches back.
- **Electricity cost** integrates the measured watts into kWh per day
  (`~/.cache/michi-istat/energy.json`) at `pricePerKwh` (default 0.35 €/kWh).
  The sensors only see CPU + GPU; set `extraWatts` to the rest of the wall
  draw (board, RAM, drives, PSU loss) once measured with a power meter. The
  month projection appears after two days of tracking.
- **Fans** need the out-of-tree `nct6687d-dkms-git` driver (MSI MAG B650
  TOMAHAWK's NCT6687 isn't in the kernel); the script installs it only on MSI
  boards and loads it at boot via `/etc/modules-load.d/nct6687.conf`. Without
  it the readout falls back to the GPU fan (0 % while the RTX 4080 idles).
- Widget options (per widget in `shell.json`, e.g.
  `omarchy bar set michi.istat pricePerKwh 0.32`): `michi.istat`:
  `pricePerKwh`, `extraWatts`, `fanSource` (`cpu`/`max`/`gpu`), `showTemps`,
  `showEnergyCost`, `pingHost`; `michi.agents-inline`: `currency`,
  `refreshSeconds`, `showCost`, `showUnready`; `michi.status`:
  `batteryThreshold`, `showMuted`.

### Mail and calendar
[Mailspring](https://getmailspring.com), installed by
[`install.d/80-mail-calendar.sh`](install.d/80-mail-calendar.sh) as the default
app for mailto links and started hidden at login. It follows the Omarchy theme
live through a pinned [omamail](https://github.com/pc799/omamail) (template,
theme-set hook, theme).
On a new machine, start and quit Mailspring once and run the script again.

### PC RGB lighting
Headless [OpenRGB](https://openrgb.org) SDK server (`openrgb-server.service`)
plus [`rgb`](bin/.local/bin/rgb) (`rgb.service`), enabled by
[`install.d/50-rgb.sh`](install.d/50-rgb.sh):
- MSI Mystic Light `JRAINBOW2` (fans, AIO pump rim, 24-pin cable, GPU pillar):
  steady Teal with two opposing 15 % Rosa arcs twisting at calm, gently varying
  speeds (~10 % brightness).
- Kingston Fury DDR5 RAM: dim static split (left stick Teal, right stick Rosa).
- Follows Omarchy theme switches live via the
  [`rgb` theme-set hook](theme/.config/omarchy/hooks/theme-set.d/rgb).
- Goes dark while the file `$XDG_RUNTIME_DIR/rgb-off` exists and returns to
  the lighting above once it is gone.

### AI mode
While a local [Basalt](https://github.com/jesdga95/basalt) model is loaded,
[`basalt-pause`](bin/.local/bin/basalt-pause) (`basalt-pause.service`) turns off
the live particle background and all PC lighting. Both return about 30 seconds
after the model is unloaded. A background switched off by hand stays off.

![fastfetch](assets/fastfetch.png)

## Install

```bash
git clone https://github.com/michicodes/my-omarchy.git ~/my-omarchy
cd ~/my-omarchy
./install.sh
```

Then log out and back in. Safe to run again. It installs
[`packages.txt`](packages.txt), links the config with
[GNU Stow](https://www.gnu.org/software/stow/) (existing files are moved to
`*.bak.<timestamp>`), applies the Omarchy settings, and runs
[`install.d/`](install.d) (snap zones, hyprexpo, theme, omarchy-particles, RGB,
menu bar, Ardia, mail and calendar, and dictation that loads its speech model
only while recording, which leaves 1.2 GB of video memory to games).

> [!NOTE]
> [`monitors.lua`](hypr/.config/hypr/monitors.lua) sets scale 1.6 for a 5K2K
> ultrawide and keeps the LG 45GX950A OLED in HDR all the time, with SDR white at
> 203 nits. Adjust it for your screen.

## Layout

```
hypr/          Hyprland overrides
solaar/        gesture button rules and solaar.service
bin/           snap-window, mx-gesture, solaar-run, rgb, basalt-pause
theme/         T3 Code theme template + theme-set hooks
fastfetch/     fastfetch config and logo
rgb/           systemd user units for OpenRGB server and rgb
basalt/        systemd user unit for AI mode
ardia/         hook that keeps Ardia's pacman repository configured
install.d/     snap zones, hyprexpo, theme, omarchy-particles, RGB, menu bar, Ardia, mail, dictation, AI mode
bar/           menu bar plugins (linked) and bar layout
themes/        theme palette (copied, not linked)
patches/       snap zones patch
state/         seed files for ~/.local/state
tools/         logo and wallpaper generators
```

The first seven are Stow packages, linked file by file (`--no-folding`).

## After an Omarchy update

- Hyprland updated: `hyprpm update`.
- Kernel updated: DKMS rebuilds the fan driver; if that fails until
  `nct6687d-dkms-git` catches up, the fan readout shows the GPU fan.
- `michi.weather` is a clone of `omarchy.weather`; if the built-in one gains
  fixes, re-clone (`omarchy plugin clone omarchy.weather`) and carry over
  `BarWidget.qml`.
- Snap zones are pinned in [`install.d/10-zones.sh`](install.d/10-zones.sh);
  bump `PIN` and check the patch still applies.

## Credits

[Omarchy](https://omarchy.org),
[CodexBar](https://github.com/steipete/CodexBar),
[nct6687d](https://github.com/Fred78290/nct6687d),
[omarchy-particles](https://github.com/michicodes/omarchy-particles),
[omarchy-zones](https://github.com/austinwilkerson/omarchy-zones),
[omamail](https://github.com/pc799/omamail),
[hyprexpo](https://github.com/sandwichfarm/hyprexpo),
[Solaar](https://github.com/pwr-Solaar/Solaar),
[particles.js](https://github.com/VincentGarreau/particles.js).

## License

[MIT](LICENSE). The patched plugin and hyprexpo keep their own licenses.

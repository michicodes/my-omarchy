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
| `Super` as `Cmd`        | app shortcuts send the `Ctrl` chord: `W` `T` `N` `Z` `F` `S` `O` `P` `R` `L`, `Shift T` `Shift N` `Shift Z` (terminals: `Ctrl Shift`, or nothing for undo, save…) |
| `Super ←→` / `↑↓`       | line start/end, document start/end (`Shift` selects) |
| `Super Q` / `H`         | close window / minimize                   |
| `Super Tab`             | window switcher with live previews ([omarchy-switcher](https://github.com/michicodes/omarchy-switcher)); `Super Q` in it closes the selected window |
| `Super Ctrl F`          | full screen                               |
| `Super +` / `-` / `0`   | browser zoom in / out / reset (monitor scaling: `Super Alt -` down) |
| `Ctrl Super Q` (🔒 key) | screensaver, locks on the first input     |
| `Super Shift 3`         | screenshot, whole screen                  |
| `Super Shift 4`         | screenshot, region or window              |
| `Super Shift 5`         | capture menu                              |
| add `Ctrl` (3 or 4)     | screenshot to clipboard only              |

Layout: German (Mac).

### MX Master gestures
[Solaar](https://github.com/pwr-Solaar/Solaar) passes the gesture button to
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
[`install.d/`](install.d) (snap zones, hyprexpo, theme, omarchy-particles, RGB).

> [!NOTE]
> [`monitors.lua`](hypr/.config/hypr/monitors.lua) sets scale 1.6 for a 5K2K
> ultrawide. Adjust it for your screen.

## Layout

```
hypr/          Hyprland overrides
solaar/        gesture button rules
bin/           snap-window, mx-gesture, rgb
theme/         T3 Code theme template + theme-set hooks
fastfetch/     fastfetch config and logo
rgb/           systemd user units for OpenRGB server and rgb
install.d/     snap zones, hyprexpo, theme, omarchy-particles, RGB
themes/        theme palette (copied, not linked)
patches/       snap zones patch
state/         seed files for ~/.local/state
tools/         logo and wallpaper generators
```

The first six are Stow packages, linked file by file (`--no-folding`).

## After an Omarchy update

- Hyprland updated: `hyprpm update`.
- Snap zones are pinned in [`install.d/10-zones.sh`](install.d/10-zones.sh);
  bump `PIN` and check the patch still applies.

## Credits

[Omarchy](https://omarchy.org),
[omarchy-particles](https://github.com/michicodes/omarchy-particles),
[omarchy-zones](https://github.com/austinwilkerson/omarchy-zones),
[hyprexpo](https://github.com/sandwichfarm/hyprexpo),
[Solaar](https://github.com/pwr-Solaar/Solaar),
[particles.js](https://github.com/VincentGarreau/particles.js).

## License

[MIT](LICENSE). The patched plugin and hyprexpo keep their own licenses.

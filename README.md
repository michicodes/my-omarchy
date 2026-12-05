<img src="assets/icon.svg" width="64" height="64" alt="">

# my-omarchy

My personal tweaks for [Omarchy](https://omarchy.org), the Arch + Hyprland setup by DHH.
They turn Omarchy's tiling desktop into something that feels closer to macOS:
floating windows with titlebars, drag-to-snap zones, Rectangle-style keyboard
snapping, and a Mission Control–style workspace overview on the mouse's
gesture button.

Built against **Omarchy 4.6 / Hyprland 0.57.2**. Feel free to borrow anything.

---

## What's in here

### 🪟 Floating by default
Every workspace starts in the floating layout, and Omarchy's `hyprbars`
titlebars show up on floating windows. Gaps and borders are off; unfocused
windows are dimmed instead so you can still tell where focus is. Switching
workspaces slides sideways, like swiping between Spaces on macOS.

### 🔢 Four workspaces
I only use a handful, so it's four: the overview is a fixed 2×2 grid of
workspaces 1–4 and swipes stop at the first and last. Workspaces are switched
by mouse swipe and the overview only, so the `Super + 1…0` keys are unbound and
the bar has no workspace numbers.

### 🧲 Drag-to-snap zones
Uses the [Floating Snap Zones](https://github.com/austinwilkerson/omarchy-zones)
shell plugin. Drag a window and drop it into a zone. Edges snap too: left/right
half, or full screen at the top edge.

This repo patches the plugin (see [`patches/omarchy-zones.patch`](patches/omarchy-zones.patch)) to:

- swap the *Four + center 50* preset for a **"Dice five"** layout: a 50 %-wide
  center zone plus four corner zones (25 % wide, half height):

  ```
  ┌──────┬────────────────┬──────┐
  │  tl  │                │  tr  │
  ├──────┤     center     ├──────┤
  │  bl  │                │  br  │
  └──────┴────────────────┴──────┘
  ```
- stop a *hidden* dock from shrinking the snap area (it only pops up on hover).
- skip Hyprland's unnumbered special workspaces (like the one minimized windows go
  to), which otherwise stop snapping altogether.

### ⌨️ Keyboard snapping
[`snap-window`](bin/.local/bin/snap-window) moves the focused window to a slice
of the screen, respecting the bar and the titlebar. Press the same shortcut
again to put the window back where it was.

| Shortcut              | Snaps to               |
| --------------------- | ---------------------- |
| `Ctrl Alt Return`     | full screen            |
| `Ctrl Alt ←`          | left third             |
| `Ctrl Alt →`          | right two-thirds       |
| `Ctrl Alt ↑`          | left half              |
| `Ctrl Alt ↓`          | right half             |

### 🔤 Keyboard
Set up for a German ISO keyboard with Mac keycaps (NuPhy Air75):

- **German (Mac) layout**, so the keycaps are right: `AltGr + L` = @,
  `AltGr + 5/6` = [ ], `AltGr + 8/9` = { }, `AltGr + 7` = |, `AltGr + E` = €.
  The left Option key stays a normal Alt.
- **`Super` works like `⌘`.** App shortcuts send the matching `Ctrl` chord:
  `Super + W T N Z F S O P R L` and `Super + Shift + T N Z` (close tab, new tab,
  undo, find, save, reload, address bar, reopen tab, private window, redo…).
  Terminals get their `Ctrl + Shift` variant, or nothing where `Ctrl` would
  mean something else (undo, save…).
- **Text navigation:** `Super + ←/→` line start/end, `Super + ↑/↓` document
  start/end, add `Shift` to select.
- **Windows:** `Super + Q` close, `Super + H`/`M` minimize, `Super + Tab` next
  window, `Super + Ctrl + F` full screen.
- **`Super + Space` opens the app launcher** (Spotlight); the Omarchy menu
  moves to `Super + Alt + Space`.

### 📸 Screenshots, macOS style
Omarchy's screenshot tool (Omasnap) on the keys a Mac uses, with `Super` as `⌘`:

| Keys                  | Captures                                          |
| --------------------- | ------------------------------------------------- |
| `Super Shift 3`       | the whole screen, saved                           |
| `Super Shift 4`       | drag a region or click a window                   |
| `Super Shift 5`       | capture menu: screenshot modes, recording, OCR, QR |
| add `Ctrl` (3 or 4)   | the same, to the clipboard only                   |

Shots land in `~/Pictures/Screenshots` and on the clipboard, with Open and Edit
buttons in the notification.

### 🖱️ MX Master gestures + workspace overview
[Solaar](https://github.com/pwr-Solaar/Solaar) hands the thumb (gesture)
button of a Logitech MX Master to [`mx-gesture`](bin/.local/bin/mx-gesture)
([`rules.yaml`](solaar/.config/solaar/rules.yaml)). While the button is held
the pointer stays put, and a swipe acts **the moment you make it** instead of
on release (which is all Solaar's built-in gestures can do):

| Gesture                       | Action                              |
| ----------------------------- | ----------------------------------- |
| hold + swipe right / left     | previous / next workspace           |
| click, or hold + swipe up     | toggle the workspace overview       |

The overview is [hyprexpo](https://github.com/sandwichfarm/hyprexpo), a
Hyprland plugin installed with `hyprpm`.

### 🎨 Theme: michi.codes
My own Omarchy theme: Tokyo Night's dark, with the teal `#29B7B3` from
[michi.codes](https://michi.codes) as the accent and macOS's Rosa `#F74F9E` as
the secondary accent. The palette is
[`themes/michi.codes/colors.toml`](themes/michi.codes/colors.toml); Omarchy
themes the terminal, editors, bar, borders and the rest from it.

How theming is organised here:

- **One palette** is the source of truth. Everything else is generated from it.
- **Apps Omarchy themes** (terminals, Neovim, btop, Chromium, …) are left to
  Omarchy.
- **Apps with my own design** get a separate, named theme next to the app's
  original, which stays untouched. The first is T3 Code: an Omarchy template
  ([`michi-t3code.json.tpl`](theme/.config/omarchy/themed/michi-t3code.json.tpl))
  rendered from the palette on every theme switch, and a
  [theme-set hook](theme/.config/omarchy/hooks/theme-set.d/michi-t3code) that
  publishes it as T3 Code's `michi-codes` theme. Tokyo Night surfaces, teal
  text, icons and buttons, a muted teal for secondary text and toggled buttons,
  Rosa for links and inline code. Switching to any other Omarchy theme puts T3
  Code back on Omarchy's own theme.
- **Wallpapers** aren't stored here (they're other people's photos);
  [`backgrounds.txt`](themes/michi.codes/backgrounds.txt) lists them and the
  installer downloads them from wallhaven.

### 🖥️ Logo + fastfetch
The logo (top of this page, [`assets/logo.svg`](assets/logo.svg)) is the particle
network from the michi.codes background grown as a sunflower: ordered Fibonacci
spirals at the centre dissolving into chaos at the rim, teal with Rosa sparks,
glowing at different depths. [`tools/network.py`](tools/network.py) draws it.

`fastfetch` shows it as an image (Ghostty speaks the kitty graphics protocol),
and so does Omarchy's About screen, which uses the same config. The info keys
are teal instead of Omarchy's green.

![fastfetch with the michi.codes logo](assets/fastfetch.png)

### 🧹 Dock
The dock is hidden and slides in over windows when you hover the screen edge,
so only the top bar takes up space.

---

## Install

On an Omarchy machine, from a terminal inside your Hyprland session:

```bash
git clone https://github.com/michicodes/my-omarchy.git ~/my-omarchy
cd ~/my-omarchy
./install.sh
```

Then log out and back in once. `install.sh` is safe to run again. It:

1. installs the packages in [`packages.txt`](packages.txt) with `omarchy pkg add`
2. links the config files into `~` with [GNU Stow](https://www.gnu.org/software/stow/)
   (any file already there is moved aside to `*.bak.<timestamp>` first)
3. sets the floating default layout and hides the dock via the `omarchy` CLI
4. runs [`install.d/`](install.d): the snap zones plugin (pinned + patched), hyprexpo
   (via `hyprpm`), and the michi.codes theme (palette, wallpapers, `omarchy theme set`)
5. points the MX Master gesture button at Solaar

> [!NOTE]
> [`monitors.lua`](hypr/.config/hypr/monitors.lua) sets a scale of 2 for a
> 5K2K ultrawide. Change or drop it for your own screen.

## Layout

```
hypr/.config/hypr/       Hyprland overrides (loaded after Omarchy's defaults)
solaar/.config/solaar/   mouse gesture rules
bin/.local/bin/          snap-window, mx-gesture
theme/.config/omarchy/   T3 Code theme template + theme-set hook
fastfetch/.config/       fastfetch config and logo
tools/network.py         draws the logo
install.d/               third-party plugins, the theme
themes/michi.codes/      the Omarchy theme's palette and wallpaper list (copied, not linked)
patches/                 local changes to the snap zones plugin
state/                   seed files copied (not linked) into ~/.local/state
packages.txt             Arch packages
install.sh               the one script to run
```

Each top-level folder above `install.d` is a Stow package, linked file by file
(`--no-folding`) so Omarchy and apps can still drop their own files next to them.
Only my overrides live here, never Omarchy's own defaults, so `omarchy update`
keeps improving the base.

## After an Omarchy update

- **Hyprland got bumped?** Rebuild the overview plugin: `hyprpm update`.
- **Snap zones:** the plugin is pinned to a commit I reviewed. To move to a
  newer one, review it, bump `PIN` in [`install.d/10-zones.sh`](install.d/10-zones.sh),
  and check the patch still applies.

## Credits

- [Omarchy](https://omarchy.org) by DHH and contributors
- [omarchy-zones](https://github.com/austinwilkerson/omarchy-zones) by Austin Wilkerson
- [hyprexpo](https://github.com/sandwichfarm/hyprexpo) by sandwich.farm
- [Solaar](https://github.com/pwr-Solaar/Solaar)

## License

[MIT](LICENSE). The patched plugin and hyprexpo keep their own licenses.

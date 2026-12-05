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
workspaces 1–4, swipes stop at the first and last, and the bar shows just 1–4
(a clone of Omarchy's workspaces widget in
[`shell/`](shell/.config/omarchy/plugins/michi.workspaces)). Workspaces are
switched by mouse swipe and the overview only, so the `Super + 1…0` keys are
unbound.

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
- **`Super + T` opens a new tab** (sends `Ctrl + T` to the focused app), like
  `⌘ T` on a Mac. This replaces Omarchy's floating/tiling toggle.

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
4. runs [`install.d/`](install.d): the snap zones plugin (pinned + patched) and hyprexpo (via `hyprpm`)
5. points the MX Master gesture button at Solaar

> [!NOTE]
> [`monitors.lua`](hypr/.config/hypr/monitors.lua) sets a scale of 2 for a
> 5K2K ultrawide. Change or drop it for your own screen.

## Layout

```
hypr/.config/hypr/       Hyprland overrides (loaded after Omarchy's defaults)
solaar/.config/solaar/   mouse gesture rules
bin/.local/bin/          snap-window, mx-gesture
shell/.config/omarchy/   bar widget (workspaces 1-4)
install.d/               third-party plugins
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

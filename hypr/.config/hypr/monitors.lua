-- Scale, resolution and arrangement are set from the monitor panel in the top
-- bar, as are refresh rate and rotation, and saved for each monitor in
-- ~/.local/state/omarchy/monitors/settings. This file is for what the panel
-- doesn't cover, and it loads after Omarchy's defaults. A choice made in the
-- panel still wins for that monitor, unless the panel's choices are switched
-- off below.
--
-- See https://wiki.hypr.land/Configuring/Basics/Monitors/
-- List current monitors and supported resolutions with: hyprctl monitors all

-- Ignore the monitor panel's saved choices, so this file alone sets every
-- monitor, such as to keep the same setup in your dotfiles across machines.
-- The panel's changes then last only until Hyprland reloads. With the panel
-- off, match a monitor by its description rather than the port it's in:
-- hl.monitor({ output = "desc:Dell Inc. DELL U2723QE", mode = "preferred", position = "auto", scale = 1.5 })
-- omarchy_monitor_panel_settings = false

-- Scale every monitor without a choice of its own (Omarchy picks "auto").
-- hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1.6 })

-- GTK and XWayland scale, a whole number (Omarchy sets 2 until a scale is
-- chosen in the panel, then follows the lowest monitor scale).
-- hl.env("GDK_SCALE", "1")

-- Keep a monitor off, such as the phantom output an Apple 6K XDR can show.
-- hl.monitor({ output = "DP-3", disabled = true })

-- Run a mode the panel doesn't offer: a resolution below 1080p or of another
-- shape, a fast rate at a resolution other than the current one, or a scale
-- outside its presets.
-- hl.monitor({ output = "DP-2", mode = "2560x1440@144", position = "auto", scale = 1.5 })

-- 10-bit color.
-- hl.monitor({ output = "DP-2", mode = "preferred", position = "auto", scale = 1, bitdepth = 10 })

-- Variable refresh rate (0 = off, 1 = always, 2 = fullscreen only, 3 = fullscreen games/video).
-- SDR apps are decoded with gamma 2.2, like a normal monitor shows them; the
-- sRGB curve would lift dark areas to grey on an OLED.
hl.config({
  misc = { vrr = 2 },
  render = {
    cm_sdr_eotf = "gamma22",
  },
  -- Hardware cursor: the monitor overlays the pointer, so it stays smooth while
  -- a game keeps the GPU busy. Hyprland's default (2, auto) picks a software
  -- cursor here and redraws the 5K picture for every pointer move.
  cursor = { no_hardware_cursors = 0 },
})

-- Kept from your earlier monitors.lua, which is saved as monitors.lua.bak.1796495796.
local omarchy_monitor_scale = 1.6

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = omarchy_monitor_scale })

-- LG UltraGear 45GX950A (5K2K WOLED): always HDR, so games and desktop share one
-- mode and nothing switches. The monitor's own menu is on "Gamer 1" with Peak
-- Brightness "High": brighter in dark scenes, because the monitor stretches the
-- whole curve there. If the desktop's brightness ever shifts with its content,
-- that is why; "Low" is the steady, most accurate setting.
--
-- The sdr* values say how SDR windows look in HDR:
-- - white at 203 nits. The panel holds about 260 full screen, so large white
--   windows never make it dim. Hyprland also tells color-managed apps (Chrome,
--   Electron) that white is 203; another value here would set them apart.
-- - black at 0.005, which maps to a pixel that is off.
-- - saturation 1.0: the panel already leans a little oversaturated in HDR.
-- Peak (603 nits) and frame average (276) come from the monitor's EDID. Leave
-- them on "High" too: it brightens the picture, not the range of the signal.
hl.monitor({
  output = "DP-3",
  mode = "preferred",
  position = "auto",
  scale = omarchy_monitor_scale,
  bitdepth = 10,
  cm = "hdr",
  sdrbrightness = 1.0,
  sdrsaturation = 1.0,
  sdr_min_luminance = 0.005,
  sdr_max_luminance = 203,
})


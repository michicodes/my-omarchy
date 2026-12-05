-- Keep only your personal keybinding overrides here. Add new bindings or
-- unbind defaults before replacing them.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable all preinstalled app/webapp bindings, set:
--   omarchy_preinstalled_bindings = false

-- Add a new binding.
-- o.bind("SUPER + SHIFT + R", "SSH", "alacritty -e ssh your-server")

-- Change an existing binding by unbinding it first, then binding the key again.
-- This example changes SUPER+SPACE from the launcher to the Omarchy root menu.
-- hl.unbind("SUPER + SPACE")
-- o.bind("SUPER + SPACE", "Omarchy menu", "omarchy-menu toggle root")

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + SHIFT + S", nil, "omarchy-capture-screenshot")
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, "omarchy-shell shell toggle omarchy.emojis")

-- Dictation keys from before Alt + Space and Right Alt became the defaults.
-- Remove these lines to give the keys back to applications.
if o.dictation_installed and o.dictation_installed() then
  o.rebind("SUPER + CTRL + X", "Toggle dictation", "omarchy-dictation toggle")
  o.bind_hold("F9", "Start dictation (push-to-talk)", "omarchy-dictation start", "Stop dictation (push-to-talk)", "omarchy-dictation stop")
end

-- Snap the focused window (script: ~/.local/bin/snap-window)
o.bind("CTRL + ALT + RETURN", "Snap window: full size", "~/.local/bin/snap-window full")
o.bind("CTRL + ALT + LEFT", "Snap window: left third", "~/.local/bin/snap-window 0 0.3333333")
o.bind("CTRL + ALT + RIGHT", "Snap window: right two-thirds", "~/.local/bin/snap-window 0.3333333 0.6666667")
o.bind("CTRL + ALT + UP", "Snap window: left half", "~/.local/bin/snap-window 0 0.5")
o.bind("CTRL + ALT + DOWN", "Snap window: right half", "~/.local/bin/snap-window 0.5 0.5")

-- macOS habit: Super+T opens a new tab (sends Ctrl+T to the focused app)
-- instead of Omarchy's floating/tiling toggle. Same down/up trick as
-- Omarchy's universal copy/paste, so no synthetic key gets stuck.
o.rebind("SUPER + T", "New tab", function()
  hl.dispatch(hl.dsp.send_key_state({ mods = "CTRL", key = "T", state = "down" }))
  hl.timer(function()
    hl.dispatch(hl.dsp.send_key_state({ mods = "CTRL", key = "T", state = "up" }))
  end, { timeout = 50, type = "oneshot" })
end)

-- Workspaces are switched by mouse swipe and the overview only (see
-- workspaces.lua and mx-gesture), so free up Super + 1..0 and their
-- move-window variants.
for workspace = 1, 10 do
  local key = "code:" .. tostring(workspace + 9)
  hl.unbind("SUPER + " .. key)
  hl.unbind("SUPER + SHIFT + " .. key)
  hl.unbind("SUPER + SHIFT + ALT + " .. key)
end

-- macOS-style screenshots (key codes, so they work on any layout; Super+Shift+3/4/5
-- are free since the workspace-number keys are unbound above):
--   Super+Shift+3  whole screen, saved   Super+Ctrl+Shift+3  whole screen, clipboard only
--   Super+Shift+4  click a window or drag a region (Omasnap "smart")
--                                        Super+Ctrl+Shift+4  same, clipboard only
--   Super+Shift+5  capture menu (screenshot modes, screen recording, OCR, QR)
-- A shot is saved to ~/Pictures/Screenshots, copied, and shown with Open/Edit buttons.
o.bind("SUPER + SHIFT + code:12", "Screenshot: whole screen", "omarchy-capture-screenshot fullscreen save")
o.bind("SUPER + CTRL + SHIFT + code:12", "Screenshot: whole screen to clipboard", "omarchy-capture-screenshot fullscreen copy")
o.bind("SUPER + SHIFT + code:13", "Screenshot: window or region", "omarchy-capture-screenshot smart")
o.bind("SUPER + CTRL + SHIFT + code:13", "Screenshot: window or region to clipboard", "omarchy-capture-screenshot smart copy")
o.bind("SUPER + SHIFT + code:14", "Capture menu", { menu = "capture" })

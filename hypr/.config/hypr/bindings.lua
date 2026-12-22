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
  o.bind("CTRL + SHIFT + code:47", "Toggle dictation", "omarchy-dictation toggle")
  o.bind_hold("F9", "Start dictation (push-to-talk)", "omarchy-dictation start", "Stop dictation (push-to-talk)", "omarchy-dictation stop")
end

-- Snap the focused window (script: ~/.local/bin/snap-window)
o.bind("CTRL + ALT + RETURN", "Snap window: full size", "~/.local/bin/snap-window full")
o.bind("CTRL + ALT + LEFT", "Snap window: left third", "~/.local/bin/snap-window 0 0.3333333")
o.bind("CTRL + ALT + RIGHT", "Snap window: right two-thirds", "~/.local/bin/snap-window 0.3333333 0.6666667")
o.bind("CTRL + ALT + UP", "Snap window: left half", "~/.local/bin/snap-window 0 0.5")
o.bind("CTRL + ALT + DOWN", "Snap window: right half", "~/.local/bin/snap-window 0.5 0.5")

-- macOS habits: Super acts like Cmd. App shortcuts are forwarded as the
-- matching Ctrl chord (terminals get their Ctrl+Shift variant, or nothing
-- when the Ctrl chord would mean something else there, like Ctrl+Z).
-- Same down/up trick as Omarchy's universal copy/paste, so no synthetic key
-- gets stuck. Super+Q (close window), Super+C/V/X/A (clipboard, select all)
-- and Super+M (minimize) already match macOS in Omarchy.
local function press(mods, key)
  hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "down" }))
  hl.timer(function()
    hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "up" }))
  end, { timeout = 50, type = "oneshot" })
end

-- Omarchy tags windows by kind (default/hypr/apps); dynamic tags end in "*".
local function active_has_tag(...)
  local window = hl.get_active_window()
  for _, tag in ipairs((window and window.tags) or {}) do
    for _, wanted in ipairs({ ... }) do
      if tag:gsub("%*$", "") == wanted then
        return true
      end
    end
  end
  return false
end

local function in_terminal()
  return active_has_tag("terminal")
end

-- app = { mods, key }; term = { mods, key } or nil to do nothing in terminals.
local function mac(keys, description, app, term)
  o.rebind(keys, description, function()
    if in_terminal() then
      if term then press(term[1], term[2]) end
    else
      press(app[1], app[2])
    end
  end)
end

local CS = "CTRL SHIFT"
mac("SUPER + W", "Close tab", { "CTRL", "W" }, { CS, "W" })
mac("SUPER + T", "New tab", { "CTRL", "T" }, { CS, "T" })
mac("SUPER + SHIFT + T", "Reopen closed tab", { CS, "T" })
mac("SUPER + N", "New window", { "CTRL", "N" }, { CS, "N" })
mac("SUPER + SHIFT + N", "New private window", { CS, "N" })
mac("SUPER + Z", "Undo", { "CTRL", "Z" })
mac("SUPER + SHIFT + Z", "Redo", { CS, "Z" })
mac("SUPER + F", "Find", { "CTRL", "F" }, { CS, "F" })
mac("SUPER + S", "Save", { "CTRL", "S" })
mac("SUPER + O", "Open", { "CTRL", "O" })
mac("SUPER + P", "Print", { "CTRL", "P" })
mac("SUPER + R", "Reload", { "CTRL", "R" })
mac("SUPER + L", "Address bar", { "CTRL", "L" })

-- Text navigation: Cmd+arrows jump to line/document start and end, with
-- Shift to select. (Replaces Omarchy's focus/swap-window arrows, which the
-- floating layout doesn't use.)
mac("SUPER + LEFT", "Line start", { "", "Home" }, { "", "Home" })
mac("SUPER + RIGHT", "Line end", { "", "End" }, { "", "End" })
mac("SUPER + UP", "Document start", { "CTRL", "Home" })
mac("SUPER + DOWN", "Document end", { "CTRL", "End" })
mac("SUPER + SHIFT + LEFT", "Select to line start", { "SHIFT", "Home" })
mac("SUPER + SHIFT + RIGHT", "Select to line end", { "SHIFT", "End" })
mac("SUPER + SHIFT + UP", "Select to document start", { CS, "Home" })
mac("SUPER + SHIFT + DOWN", "Select to document end", { CS, "End" })

-- Window keys in their macOS spots.
o.rebind("SUPER + CTRL + F", "Full screen", function()
  local window = hl.get_active_window()
  if window and o.mark_manual_fullscreen_toggle then
    o.mark_manual_fullscreen_toggle(window)
  end
  hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen" }))
end, { dont_inhibit = true })
o.rebind("SUPER + H", "Hide (minimize to the dock)", "omarchy-hyprland-window-minimize")
-- Cmd+Tab: the omarchy-switcher shell plugin (github.com/michicodes/omarchy-switcher,
-- installed by install.d/45-switcher.sh) brings its own bindings: Super+Tab,
-- Super+Shift+Tab, switching on Super release, and Super+Q closing the
-- selected window while the switcher is up.
local switcher_bindings = os.getenv("HOME") .. "/.config/omarchy/plugins/omarchy-switcher/hypr/switcher.lua"
local file = io.open(switcher_bindings)
if file then
  file:close()
  dofile(switcher_bindings)
  -- Never let a fullscreen game inhibit the app switcher.
  o.rebind("SUPER + TAB", "Switch windows", hl.dsp.global("omarchy-switcher:next"), { dont_inhibit = true })
  o.rebind("SUPER + SHIFT + TAB", "Switch windows back", hl.dsp.global("omarchy-switcher:prev"), { dont_inhibit = true })
end

-- Workspaces are switched by mouse swipe and the overview only (see
-- workspaces.lua and mx-gesture), so free up Super + 1..0 and their
-- move-window variants.
for workspace = 1, 10 do
  local key = "code:" .. tostring(workspace + 9)
  hl.unbind("SUPER + " .. key)
  hl.unbind("SUPER + SHIFT + " .. key)
  hl.unbind("SUPER + SHIFT + ALT + " .. key)
end

-- Move the focused window between workspaces 1..4 (matching workspaces.lua
-- and mx-gesture): Ctrl+Alt+Shift+Left/Right slides to the adjacent workspace,
-- Ctrl+Alt+1..4 jumps directly. While a fullscreen game reserves workspace 4,
-- non-game windows stay within workspaces 1..3.
local MAX_WORKSPACE = 4

local function max_workspace_for(window)
  if o.game_workspace_reserved and o.game_workspace_reserved() and window and not o.has_tag(window, "game") then
    return MAX_WORKSPACE - 1
  end
  return MAX_WORKSPACE
end

local function move_window_to(target)
  return function()
    local window = hl.get_active_window()
    if not window then return end
    if target > max_workspace_for(window) then return end
    o.workspaces.move_window(target)()
  end
end

local function move_window_step(step)
  return function()
    local window = hl.get_active_window()
    local monitor = hl.get_active_monitor()
    if not window or not monitor then return end
    local current = (window.workspace and window.workspace.id) or (monitor.active_workspace and monitor.active_workspace.id)
    if not current or current < 1 then return end
    local slot = ((current - 1) % o.workspaces.slots) + 1
    local target = math.max(1, math.min(max_workspace_for(window), slot + step))
    if target ~= slot then
      o.workspaces.move_window(target)()
    end
  end
end

o.bind("CTRL + ALT + SHIFT + LEFT", "Move window to previous workspace", move_window_step(-1), { dont_inhibit = true })
o.bind("CTRL + ALT + SHIFT + RIGHT", "Move window to next workspace", move_window_step(1), { dont_inhibit = true })

for workspace = 1, MAX_WORKSPACE do
  local key = "code:" .. tostring(workspace + 9)
  o.bind("CTRL + ALT + " .. key, "Move window to workspace " .. workspace, move_window_to(workspace), { dont_inhibit = true })
end

-- Cmd +/-/0 zoom, in browsers only (key codes for the German layout's
-- + - 0 keys); elsewhere the keys do nothing. Super+- was Omarchy's
-- "monitor scaling up", far too easy to hit by accident; scaling down stays
-- on Super+Alt+-. Below the workspace loop, which unbinds Super+0.
local function browser_zoom(keys, description, key)
  o.rebind(keys, description, function()
    if active_has_tag("chromium-based-browser", "firefox-based-browser") then
      press("CTRL", key)
    end
  end)
end
browser_zoom("SUPER + code:35", "Zoom in (browser)", "plus")
browser_zoom("SUPER + code:61", "Zoom out (browser)", "minus")
browser_zoom("SUPER + code:19", "Reset zoom (browser)", "0")

-- Mail and calendar on Omarchy's own keys (were: HEY's web apps), both in
-- Mailspring, installed by install.d/80-mail-calendar.sh.
o.rebind("SUPER + SHIFT + E", "Email", { launch = "mailspring mailspring://open-inbox" })
o.rebind("SUPER + SHIFT + ALT + E", "New email", { launch = "mailspring mailto:" })
o.rebind("SUPER + SHIFT + C", "Calendar", { launch = "mailspring mailspring://open-calendar" })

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

-- The NuPhy's lock key sends macOS's Ctrl+Cmd+Q: start the screensaver and
-- lock on the first key or mouse move (particles.network shell plugin).
o.bind("SUPER + CTRL + code:24", "Screensaver and lock", "omarchy-shell particles.network lock")

hl.bind("SHIFT + SUPER + 2", hl.dsp.global("com.t3tools.T3Code:capture-window"))

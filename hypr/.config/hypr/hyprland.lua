-- Learn how to configure Hyprland: https://wiki.hypr.land/Configuring/Start/

-- Omarchy's bootstrap keeps path setup out of this user config.
dofile((os.getenv("OMARCHY_PATH") or "/usr/share/omarchy") .. "/default/hypr/bootstrap.lua")

-- Disable all Omarchy default bindings. Add your own in hypr/bindings.lua.
-- omarchy_default_bindings = false
--
-- Or disable only bindings for Omarchy's preinstalled apps/web apps while
-- keeping core window-manager bindings:
-- omarchy_preinstalled_bindings = false

-- Load Omarchy defaults.
require("default.hypr.omarchy")

-- Put your personal overrides in these files. They're loaded after Omarchy's
-- defaults so package updates can improve the defaults without rewriting your
-- ~/.config/hypr files.
require("hypr.monitors")
require("hypr.input")
require("hypr.bindings")
require("hypr.looknfeel")
require("hypr.workspaces")
require("hypr.autostart")

-- Toggle config flags dynamically.
require("default.hypr.toggles")

-- Add any other personal Hyprland configuration below.
-- o.window("qemu", { workspace = "5" })

-- World of Warcraft (launched via Omarchy's standalone Battle.net / umu-launcher,
-- class steam_app_battlenet on XWayland or wow.exe under Wine Wayland for HDR).
-- Place the game in true fullscreen on its own workspace (4) so the Omarchy bar
-- stays hidden, idle is inhibited, VRR activates, and Super+Tab / MX swipe
-- switches cleanly back to desktop apps while WoW stays fullscreen.
-- suppress_event blocks Wine/WoW from dropping out of fullscreen right after
-- D3D12 init when set to "Fullscreen (Windowed)" (and keeps global "maximize").
o.window({ class = "^(steam_app_battlenet|[wW]ow\\.exe)$", title = "^World of Warcraft$" }, {
  tag = "+game",
  content = "game",
  workspace = "4",
  fullscreen = true,
  suppress_event = "fullscreen maximize",
  idle_inhibit = "fullscreen",
  ["hyprbars:no_bar"] = true,
  no_dim = true,
})

-- Mirror Omarchy's battlenet.lua float rule when Battle.net runs under native
-- Wine Wayland (PROTON_ENABLE_WAYLAND=1 for HDR).
o.window({ class = "^[bB]attle\\.net\\.exe$", title = "^Battle\\.net$" }, {
  float = true,
  suppress_event = "fullscreen maximize",
})

-- Route all Omarchy-tagged games (Steam, Proton, RetroArch, Minecraft, WoW, …)
-- onto workspace 4 so games have their own dedicated Space.
o.window({ tag = "game" }, { workspace = "4" })

-- Reserve workspace 4 whenever a fullscreen game is on it:
-- 1. Any non-game window opened while you're on workspace 4 is routed directly
--    to your last desktop workspace (1..3) before mapping, so it never kicks the
--    game out of fullscreen.
-- 2. Any non-game window moved onto workspace 4 (e.g. dock unminimize or a
--    stray move) is bounced to workspaces 1..3 while keeping the game fullscreen.
-- 3. When no fullscreen game is on workspace 4, the rule turns off and
--    workspace 4 acts like a normal workspace again.
do
  local GAME_WORKSPACE = 4
  local RULE_NAME = "michi-reserve-game-workspace"
  local last_desktop_ws = 1
  local reserved_game_addr = nil
  local manual_unfullscreen = {}

  local function is_wow(window)
    return window ~= nil and (window.title or "") == "World of Warcraft"
  end

  local function is_fullscreen_game(window)
    return window ~= nil and o.has_tag(window, "game") and (window.fullscreen or 0) == 2
  end

  function o.mark_manual_fullscreen_toggle(window)
    if not window or not window.address then return end
    if (window.fullscreen or 0) == 2 then
      manual_unfullscreen[window.address] = true
    else
      manual_unfullscreen[window.address] = nil
    end
  end

  local function keep_wow_fullscreen(window)
    if not is_wow(window) or manual_unfullscreen[window.address] then return end
    local ws_id = window.workspace and tonumber(window.workspace.id)
    if ws_id == GAME_WORKSPACE and (window.fullscreen or 0) ~= 2 then
      hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "set", window = "address:" .. window.address }))
    end
  end

  local function fullscreen_game_on_ws4()
    for _, window in ipairs(hl.get_workspace_windows(tostring(GAME_WORKSPACE))) do
      if is_fullscreen_game(window) then
        return window
      end
    end
    return nil
  end

  function o.game_workspace_reserved()
    return reserved_game_addr ~= nil or fullscreen_game_on_ws4() ~= nil
  end

  local function sync_game_workspace()
    local game = fullscreen_game_on_ws4()
    reserved_game_addr = game and game.address or nil
    if game then
      hl.window_rule({
        name = RULE_NAME,
        enabled = true,
        match = {
          workspace = tostring(GAME_WORKSPACE),
          tag = "negative:game",
          modal = false,
          pin = false,
        },
        workspace = tostring(last_desktop_ws),
      })
    else
      hl.window_rule({ name = RULE_NAME, enabled = false })
    end
  end

  local function on_workspace_active(ws)
    local id = ws and tonumber(ws.id)
    if id and id >= 1 and id <= 3 then
      last_desktop_ws = id
      if reserved_game_addr then
        sync_game_workspace()
      end
    elseif id == GAME_WORKSPACE then
      -- Whenever returning to workspace 4, ensure WoW is still fullscreen
      -- (unless explicitly toggled out with Super+Ctrl+F).
      for _, window in ipairs(hl.get_workspace_windows(tostring(GAME_WORKSPACE))) do
        keep_wow_fullscreen(window)
      end
      hl.timer(sync_game_workspace, { type = "oneshot", timeout = 15 })
    end
  end

  local mon = hl.get_active_monitor()
  if mon and mon.active_workspace then
    on_workspace_active(mon.active_workspace)
  end

  hl.on("workspace.active", on_workspace_active)

  hl.on("window.fullscreen", function(window)
    -- Wine-Wayland / gxRestart can drop fullscreen on its own; re-assert it
    -- unless the user manually toggled fullscreen with Super+Ctrl+F.
    if is_wow(window) and not manual_unfullscreen[window.address] and (window.fullscreen or 0) ~= 2 then
      local addr = "address:" .. window.address
      hl.timer(function()
        local w = hl.get_window(addr)
        if w then keep_wow_fullscreen(w) end
        sync_game_workspace()
      end, { type = "oneshot", timeout = 50 })
      return
    end
    hl.timer(sync_game_workspace, { type = "oneshot", timeout = 15 })
  end)

  hl.on("window.open", function(window)
    -- If you tab away while WoW is initializing, make sure fullscreen still sticks.
    if is_wow(window) then
      local addr = "address:" .. window.address
      hl.timer(function()
        local w = hl.get_window(addr)
        if w then keep_wow_fullscreen(w) end
        sync_game_workspace()
      end, { type = "oneshot", timeout = 300 })
      return
    end
    hl.timer(sync_game_workspace, { type = "oneshot", timeout = 1 })
  end)

  hl.on("window.destroy", function(window)
    if window and window.address then
      manual_unfullscreen[window.address] = nil
    end
    hl.timer(sync_game_workspace, { type = "oneshot", timeout = 1 })
  end)

  hl.on("window.move_to_workspace", function(window, workspace)
    local target_id = workspace and tonumber(workspace.id)
    if target_id == GAME_WORKSPACE and window and not o.has_tag(window, "game") and not window.pinned then
      local game_addr = reserved_game_addr
      if not game_addr then
        local game = fullscreen_game_on_ws4()
        game_addr = game and game.address or nil
      end
      if game_addr and game_addr ~= window.address then
        local win_addr = "address:" .. window.address
        local keep_game = "address:" .. game_addr
        local dest = tostring(last_desktop_ws)
        hl.timer(function()
          hl.dispatch(hl.dsp.window.move({ workspace = dest, follow = true, window = win_addr }))
          hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "set", window = keep_game }))
          sync_game_workspace()
        end, { type = "oneshot", timeout = 5 })
        return
      end
    end
    hl.timer(sync_game_workspace, { type = "oneshot", timeout = 1 })
  end)

  hl.on("config.reloaded", sync_game_workspace)
  sync_game_workspace()
end

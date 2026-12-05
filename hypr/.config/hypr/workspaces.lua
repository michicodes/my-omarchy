-- Per-workspace layout configuration.
-- https://wiki.hypr.land/Configuring/Basics/Workspace-Rules/

-- Master layout options (apply to any workspace using the "master" layout).
hl.config({
  master = {
    -- Master (browser) takes 50% of the width, leaving 25% per side column.
    mfact = 0.5,

    -- New windows join the side stacks instead of stealing the master slot.
    new_status = "slave",

    -- Always center the master, even when it is the only window.
    -- (0 = always_center_master; default 2 only centers with >=2 slaves.)
    slave_count_for_center_master = 0,

    -- Keep the master centered when the side stacks are empty.
    always_keep_position = true,
  },
})

-- Workspace 1: centered master (browser in the middle, apps stacked on the sides).
-- Disabled for floating (macOS-like) layout:
-- hl.workspace_rule({
--   workspace = "1",
--   layout = "master",
--   layout_opts = { orientation = "center" },
-- })

-- Workspace 2: two-pane split, 1/3 (browser/agent) + 2/3 (IDE), full height.
-- Uses the scrolling layout so each app can carry its own column width.
-- Disabled for floating (macOS-like) layout:
-- hl.workspace_rule({
--   workspace = "2",
--   layout = "scrolling",
--   layout_opts = { direction = "right" },
-- })

-- Per-app starting column widths (only take effect on scrolling workspaces).
o.window("cursor", { scrolling_width = 0.667 })
o.window("chromium", { scrolling_width = 0.333 })
o.window("org.omarchy.agent", { scrolling_width = 0.333 })

-- Keep to four workspaces: the overview is a fixed 2x2 grid of 1-4
-- (empty ones included), and mouse swipes stop at 1 and 4 (see mx-gesture).
-- Guarded because the plugin is loaded by hyprpm just after the config.
if hl.plugin and hl.plugin.hyprexpo then
  hl.config({
    plugin = {
      hyprexpo = {
        columns = 2,
        rows = 2,
        workspace_method = "first 1",
        skip_empty = 0,
        max_workspace = 4,
        overview_mode = "grid",
      },
    },
  })
end

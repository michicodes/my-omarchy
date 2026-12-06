# michi.switcher

A macOS-style `Super + Tab` window switcher for the [Omarchy](https://omarchy.org)
shell, with live window previews.

- **Quick `Super + Tab`** jumps straight back to the previous window, without
  flashing anything.
- **Hold `Super`, tap `Tab`** to show every window on every workspace, most
  recently used first (minimized windows last). `Shift + Tab`, the arrow keys
  or `Super + ←/→` step through them; the mouse picks one too.
- **Let go of `Super`** to switch. A minimized window comes back to the
  current workspace.
- **`Super + Q`** closes the selected window, **`Escape`** or a click outside
  closes the switcher without switching.

Colors and font follow the current Omarchy theme.

## Install

Link (or copy) this folder to `~/.config/omarchy/plugins/michi.switcher`, then:

```bash
omarchy plugin enable michi.switcher
```

and bind the keys in `~/.config/hypr/bindings.lua`:

```lua
o.rebind("SUPER + TAB", "Switch windows", hl.dsp.global("michi.switcher:next"))
o.rebind("SUPER + SHIFT + TAB", "Switch windows back", hl.dsp.global("michi.switcher:prev"))
for _, key in ipairs({ "SUPER_L", "SUPER_R" }) do
  o.bind(key, "Switch to the selected window", hl.dsp.global("michi.switcher:commit"),
    { release = true, transparent = true, ignore_mods = true, non_consuming = true })
end
-- Optional: Super+Q closes the selected window while the switcher is up.
o.rebind("SUPER + Q", "Close window", function()
  if #hl.get_layers({ namespace = "michi-switcher" }) > 0 then
    hl.dispatch(hl.dsp.global("michi.switcher:quit"))
  else
    hl.dispatch(hl.dsp.window.close())
  end
end)
```

## IPC

`omarchy-shell michi.switcher <next|prev|commit|cancel|quit|show>`

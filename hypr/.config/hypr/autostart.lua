-- Extra autostart processes.
-- o.launch_on_start("my-service")

-- Solaar: MX Master thumb-button gestures (rules in ~/.config/solaar/rules.yaml)
o.launch_on_start("solaar --window=hide")

-- hyprexpo workspace overview plugin, installed with hyprpm (opened by the MX Master gesture button via Solaar)
o.exec_on_start("hyprpm reload -n && hyprctl reload")

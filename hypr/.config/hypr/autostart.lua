-- Extra autostart processes.
-- o.launch_on_start("my-service")
-- Solaar is managed by systemd user unit solaar.service (running solaar-run).

-- hyprexpo workspace overview plugin, installed with hyprpm (opened by the MX Master gesture button via Solaar)
o.exec_on_start("hyprpm reload -n && hyprctl reload")

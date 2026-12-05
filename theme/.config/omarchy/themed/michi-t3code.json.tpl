{
  "name": "michi.codes",
  "appearance": "{{ mode }}",
  "canvas": "{{ background }}",
  "accent": "{{ accent }}",
  "colors": {
    "chrome": "{{ background }}",
    "toolbar": "{{ background }}",
    "toolbarForeground": "{{ accent }}",
    "toolbarBorder": "{{ mix background foreground 12% }}",
    "toolbarControl": "{{ background }}",
    "toolbarControlForeground": "{{ accent }}",
    "toolbarControlHover": "{{ mix background foreground 8% }}",

    "text": "{{ foreground }}",
    "textMuted": "{{ mix accent muted 50% }}",
    "mutedForeground": "{{ mix accent muted 50% }}",
    "placeholder": "{{ mix accent muted 50% }}",
    "secondaryLabel": "{{ mix accent muted 50% }}",
    "iconMuted": "{{ mix accent muted 50% }}",
    "accentSurface": "{{ mix accent muted 50% }}",
    "accentSurfaceForeground": "{{ background }}",

    "update": "{{ magenta }}",
    "updateForeground": "{{ background }}",
    "updateSurface": "{{ mix background magenta 18% }}",
    "searchMatchBackground": "{{ mix background magenta 35% }}",
    "searchMatchForeground": "{{ bright_foreground }}",
    "searchMatchActiveBackground": "{{ magenta }}",
    "searchMatchActiveForeground": "{{ background }}",
    "border": "{{ mix background foreground 12% }}",
    "input": "{{ mix background foreground 40% }}",
    "focus": "{{ accent }}",

    "surface": "{{ background }}",
    "surfaceRaised": "{{ mix background foreground 4% }}",
    "surfaceOverlay": "{{ background }}",
    "secondary": "{{ mix background foreground 8% }}",
    "secondaryForeground": "{{ accent }}",

    "messageSurface": "{{ mix background foreground 8% }}",
    "messageForeground": "{{ foreground }}",
    "messageActionHover": "{{ mix background foreground 18% }}",

    "sidebar": "{{ background }}",
    "sidebarForeground": "{{ accent }}",
    "sidebarMutedForeground": "{{ mix accent muted 50% }}",
    "sidebarBorder": "{{ mix background foreground 12% }}",
    "sidebarControlSurface": "{{ mix background foreground 4% }}",
    "sidebarRowHover": "{{ mix background foreground 8% }}",
    "sidebarRowActive": "{{ mix background foreground 18% }}",
    "sidebarRowSelected": "{{ mix background foreground 18% }}",

    "error": "{{ mix red foreground 35% }}",
    "warning": "{{ mix yellow foreground 35% }}",

    "codeBackground": "{{ dark_background }}",
    "codeForeground": "{{ foreground }}",

    "terminalBackground": "{{ background }}",
    "terminalForeground": "{{ foreground }}",
    "terminalCursor": "{{ magenta }}",
    "terminalSelection": "{{ selection }}",
    "terminalScrollbar": "{{ muted }}",
    "terminalScrollbarHover": "{{ dark_foreground }}"
  },
  "css": "/* michi.codes: Tokyo Night surfaces as Omarchy draws them; text, icons and buttons in my teal.\n   Muted text, placeholders and muted icons (teal mixed 50% toward the darker blue-grey muted) are set through T3 Code's own colour slots above;\n   unset, T3 Code derives them as a grey-green blend. */\n:root, .dark {\n  --primary: {{ accent }} !important;\n  --t3-primary: {{ accent }} !important;\n  --primary-foreground: {{ background }} !important;\n  --t3-primary-foreground: {{ background }} !important;\n}\n/* Buttons that turn on with T3 Code's accent surface (panel toggles, word wrap, ...):\n   dark icons on the muted teal instead of teal on teal. Scoped to that exact class so\n   other pressed buttons (like the sidebar toggle) keep their normal icon. */\n[data-pressed][class*=\"data-pressed:bg-accent\"] {\n  --control-icon-color: {{ background }} !important;\n  color: {{ background }} !important;\n}\n[data-pressed][class*=\"data-pressed:bg-accent\"] svg { color: {{ background }} !important; }\n/* Secondary accent, macOS Rosa (magenta in the palette), used sparingly:\n   links and inline code while reading, plus selection. */\n.chat-markdown a, .chat-markdown-file-link { color: {{ magenta }} !important; }\n.chat-markdown :not(pre) > code { color: {{ magenta }} !important; }\n::selection { background: {{ mix background magenta 35% }} !important; color: {{ bright_foreground }} !important; }\n"
}

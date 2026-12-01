#!/usr/bin/env python3
"""Pywal -> Antigravity desktop app via codex-theme (no manual paste, no BetterGravity).

codex-theme (nkjDSLcvanv/antigravity-codex-theme) is a local CDP injector
that does NOT modify the Antigravity install package; it supports
Antigravity 2.30.x ~ 2.35.2+ on Linux, needs Node >= 22.13. Install it
once, theme module only:

    git clone https://github.com/nkjDSLcvanv/antigravity-codex-theme.git
    cd antigravity-codex-theme
    node install.mjs install --only theme
    node --disable-warning=ExperimentalWarning install.mjs doctor

Then turn ON "Codex Light & Dark Theme" in Antigravity Settings ->
Codex Theme.

Why the CSS is written this way (learned 2026-11-27, the hard way):
- v1 only wrote custom.css with `:root` variables. It changed nothing:
  `--only theme` leaves the `customCss` module off, so the file was
  never injected at all.
- v2 also wrote themeVars + enabled `customCss` in config.json. The
  daemon injected it (doctor: hasUserStyle true) but the app stayed
  charcoal. Root cause is CSS specificity: the Codex dark theme sets
  its variables with `!important` on selectors like
  `html[data-ag-theme-mode="dark"] body` (specificity 0,1,2), which
  beats `:root` (0,1,0) even though both are `!important`.
  Turning the theme OFF restores the native Appearance colors, which
  proves the native layer owns bg/fg/accent and the Codex layer sits
  on top of it.
- v3 therefore declares the same variables on selectors that outrank
  the theme's own (e.g. `html[data-ag-preset][data-ag-theme-mode=
  "dark"] body[data-agy-theme].dark`, specificity 0,4,2), and also
  overrides the theme's hardcoded surfaces (composer tray/card,
  selected sidebar row, markdown text) that no variable reaches.
- v4 (full review 2026-11-27): v3 recolored the sidebar, the
  conversation and the send button, but the Settings dialog, the Codex
  panel and the Customizations page stayed charcoal. Those surfaces
  use the settings panel's own `--ag-s-*` variables, which the Codex
  dark palette hardcodes in core/styles/45-settings-ui.css (e.g.
  `--ag-s-primary: #2C67C5`, `--ag-s-surface: #2B2B2B`) instead of
  reading the theme variables -- so v4 overrides `--ag-s-*` on the
  settings pane elements and paints the settings right pane and the
  main content body directly. v4 fixed the Settings dialog; the
  Automations/Customizations pages stayed charcoal.
- v5: the daemon only injects into the main page target and
  `plugin://swarm--` iframes (core/daemon/cdp-bridge.mjs); other
  frames never see custom.css, and the repo has no rule at all for
  the pages' container. Last targeted try: paint the sheet/shell
  containers (`.agy-sheet[data-sheet-inset]`, `.agy-inset-shell`,
  `main`) directly. If v5 still leaves those two pages charcoal,
  they render in a frame custom.css cannot reach and the Codex route
  has a hard ceiling -- toggle OFF + native Appearance is then the
  only perfect state.

This script writes both override paths, preserving other keys in
user/config.json:

1. `user/config.json` -> `modules.customCss = true`,
   `modules.theme = true`, `preset = "codex-dark"`, `themeVars`.
2. `user/custom.css` -> the high-specificity pywal overrides.

Hook it into KDE Material You Colors so it runs after every wallpaper
change:

    # ~/.config/kde-material-you-colors/config.conf, [CUSTOM] section:
    on_change_hook = python3 /home/dh6k/nyarch-utilities/pywal/sync-pywal-antigravity-codex.py

Flow: wallpaper change -> Material You rewrites ~/.cache/wal/colors.json
(pywal=True; do NOT run `wal -i`) -> hook runs this script -> config +
custom.css updated -> codex-theme daemon injects live, no paste, no
restart.

Usage (manual test):
    python3 pywal/sync-pywal-antigravity-codex.py
"""
import json
import sys
from pathlib import Path

HOME = Path.home()
WAL_JSON = HOME / ".cache" / "wal" / "colors.json"
USER_DIR = HOME / ".gemini" / "antigravity" / "codex-theme" / "user"
CONFIG = USER_DIR / "config.json"
OUT = USER_DIR / "custom.css"


def _rgb(hexcolor: str) -> tuple:
    h = hexcolor.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def rgba(hexcolor: str, alpha: float) -> str:
    r, g, b = _rgb(hexcolor)
    return f"rgba({r}, {g}, {b}, {alpha})"


def blend(hex_a: str, hex_b: str, t: float) -> str:
    """Mix hex_a towards hex_b by t (0..1)."""
    ra, ga, ba = _rgb(hex_a)
    rb, gb, bb = _rgb(hex_b)
    r = round(ra + (rb - ra) * t)
    g = round(ga + (gb - ga) * t)
    b = round(ba + (bb - ba) * t)
    return f"#{r:02x}{g:02x}{b:02x}"


def main() -> int:
    if not WAL_JSON.exists():
        print(f"no {WAL_JSON} -- check kde-material-you-colors has pywal=True, then change wallpaper once", file=sys.stderr)
        return 1
    wal = json.loads(WAL_JSON.read_text())
    sp, c = wal["special"], wal["colors"]
    bg, fg, accent = sp["background"], sp["foreground"], c["color4"]
    accent2 = c["color6"]
    base = c["color0"]            # sidebar / shell / card base
    muted_fg = c["color8"]        # dimmed text / borders base
    raised = blend(bg, fg, 0.12)  # composer card, selected row
    tray = blend(bg, fg, 0.07)    # composer tray
    theme_vars = {
        "--background": bg,
        "--foreground": fg,
        "--primary": accent,
        "--accent": accent2,
        "--sidebar": base,
        "--background-secondary": base,
        "--text": fg,
        "--text-muted": muted_fg,
        "--success": c["color2"],
        "--warning": c["color3"],
        "--error": c["color1"],
        "--border": muted_fg,
    }

    # 1. config.json: enable the modules, set preset + themeVars, keep the rest.
    cfg = {}
    if CONFIG.exists():
        try:
            cfg = json.loads(CONFIG.read_text())
        except json.JSONDecodeError:
            print(f"warning: {CONFIG} is not valid JSON, starting fresh", file=sys.stderr)
            cfg = {}
    if not isinstance(cfg, dict):
        cfg = {}
    modules = cfg.get("modules")
    if not isinstance(modules, dict):
        modules = {}
        cfg["modules"] = modules
    modules["theme"] = True
    modules["customCss"] = True
    cfg["preset"] = "codex-dark"
    cfg["themeVars"] = theme_vars
    USER_DIR.mkdir(parents=True, exist_ok=True)
    CONFIG.write_text(json.dumps(cfg, indent=2) + "\n")
    print(f"wrote {CONFIG} (preset=codex-dark, themeVars + customCss on)")

    # 2. custom.css: same palette, on selectors that outrank the Codex
    # dark theme's own `!important` variable block.
    dark_sel = (
        'html[data-ag-preset][data-ag-theme-mode="dark"] body[data-agy-theme].dark,\n'
        'html[data-ag-preset] body.dark,\n'
        'html[data-ag-theme-mode="dark"] body,\n'
        'body.dark,\n'
        'body.theme-dark'
    )
    css = f"""/**
 * Pywal (via KDE Material You Colors) -- regenerated by on_change_hook.
 * Injected live by antigravity-codex-theme; do not edit by hand.
 * NOTE: variables live on the high-specificity selectors below, not
 * :root -- the Codex dark theme's own !important block outranks :root.
 */
{dark_sel} {{
  --background: {bg} !important;
  --content: {bg} !important;
  --foreground: {fg} !important;
  --primary: {accent} !important;
  --primary-foreground: {bg} !important;
  --editor-selection-background: {rgba(accent, 0.38)} !important;
  --editor-comment-selection-background: {rgba(accent, 0.24)} !important;
  --shell: {base} !important;
  --sidebar: {base} !important;
  --vscode-sideBar-background: {base} !important;
  --sidebar-secondary: {raised} !important;
  --sidebar-muted: {rgba(fg, 0.06)} !important;
  --sidebar-border: {rgba(fg, 0.08)} !important;
  --secondary: {rgba(fg, 0.08)} !important;
  --secondary-foreground: {fg} !important;
  --muted: {rgba(fg, 0.05)} !important;
  --muted-foreground: {muted_fg} !important;
  --placeholder: {muted_fg} !important;
  --card: {base} !important;
  --card-border: {rgba(fg, 0.09)} !important;
  --card-edge: {rgba(fg, 0.08)} !important;
  --sash-line: {rgba(fg, 0.09)} !important;
  --border: {rgba(fg, 0.08)} !important;
  --glass: {raised} !important;
  --glass-border: {rgba(fg, 0.09)} !important;
  --glass-highlight: {rgba(fg, 0.06)} !important;
  --scrim: rgba(0, 0, 0, 0.65) !important;
  --onyx-frame: {raised} !important;
  --onyx-well: {base} !important;
  --onyx-raised: {raised} !important;
  --onyx-selected: {raised} !important;
  --onyx-key: {tray} !important;
  --home-glow: transparent !important;
  --error: {c["color1"]} !important;
  --warning: {c["color3"]} !important;
  --link: {accent} !important;
  --success: {c["color2"]} !important;
  --ag-composer-tray-bg: {tray} !important;
  --ag-composer-tray-border: transparent !important;
  --ag-composer-card-bg: {raised} !important;
  --ag-composer-card-border: {rgba(fg, 0.07)} !important;
  --ag-composer-top-fg: {fg} !important;
  --ag-composer-top-hover-bg: {rgba(fg, 0.08)} !important;
  --ag-composer-top-hover-fg: {fg} !important;
  --ag-composer-ctrl-fg: {fg} !important;
  --ag-send-btn-bg: {accent} !important;
  --ag-send-btn-hover-bg: {accent2} !important;
  --ag-send-btn-border: {rgba(fg, 0.12)} !important;
  --ag-sidebar-fg: {fg} !important;
  --ag-sidebar-row-fg: {fg} !important;
  --ag-sidebar-header-fg: {muted_fg} !important;
  --ag-sidebar-header-title-fg: {fg} !important;
  --ag-sidebar-selected-fg: {fg} !important;
  --ag-sidebar-muted-fg: {muted_fg} !important;
  --ag-menu-item-fg: {fg} !important;
  --ag-menu-header-fg: {muted_fg} !important;
  --ag-dialog-title-fg: {fg} !important;
  --ag-dialog-item-fg: {fg} !important;
  --code-foreground: {fg} !important;
}}

body {{
  background: {bg} !important;
  color: {fg} !important;
}}

/* Hardcoded surfaces the variables do not reach (same selectors as
   the Codex dark theme, recolored). */
:is(html[data-ag-theme-mode="dark"] body, body.dark) :is(#antigravity\\.agentSidePanelInputBox, [id="antigravity.agentSidePanelInputBox"], .surface-composer, .surface-composer.bg-card-border) {{
  background-color: {tray} !important;
}}

:is(html[data-ag-theme-mode="dark"] body, body.dark) :is(
  .surface-composer > .surface-composer-card,
  .surface-composer-card.bg-card,
  [id="antigravity.agentSidePanelInputBox"] .surface-composer-card,
  [id="antigravity.agentSidePanelInputBox"] > div.bg-card
) {{
  background-color: {raised} !important;
  border: 1px solid {rgba(fg, 0.07)} !important;
}}

body[data-agy-theme].dark .agy-sidebar-row[data-selected="true"],
:is(html[data-ag-theme-mode="dark"] body, body.dark) :is([data-testid="conversation-row-sidebar"][data-selected="true"], .agy-sidebar-row[data-selected="true"]) {{
  background-color: {raised} !important;
}}

:is(html[data-ag-theme-mode="dark"] body, body.dark, body.theme-dark) :is([data-markdown-root], [data-testid="user-message-content"], .prose, .markdown) {{
  color: {fg} !important;
}}

:is(html[data-ag-theme-mode="dark"] body, body.dark, body.theme-dark) :is([data-markdown-root], [data-testid="user-message-content"], .select-text, .prose, .markdown) :is(h1, h2, h3, h4, h5, h6, strong, b) {{
  color: {fg} !important;
}}

/* Settings panel surfaces: the Codex dark palette hardcodes its own
   --ag-s-* variables in 45-settings-ui.css (e.g. --ag-s-primary
   #2C67C5, --ag-s-surface #2B2B2B) instead of reading the theme
   variables above, so they need their own override on the pane
   elements themselves. */
html[data-ag-preset][data-ag-theme-mode="dark"] body[data-agy-theme].dark :is(#ag-settings-nav-wrap, #ag-settings-pane, #ag-settings-model-menu, #ag-settings-effort-menu, #ag-settings-font-menu) {{
  --ag-s-bg: {bg} !important;
  --ag-s-sidebar: {base} !important;
  --ag-s-selected: {raised} !important;
  --ag-s-hover: {rgba(fg, 0.06)} !important;
  --ag-s-card: {raised} !important;
  --ag-s-surface: {tray} !important;
  --ag-s-border: {rgba(fg, 0.09)} !important;
  --ag-s-hairline: {rgba(fg, 0.07)} !important;
  --ag-s-fg: {fg} !important;
  --ag-s-fg-2: {fg} !important;
  --ag-s-fg-3: {muted_fg} !important;
  --ag-s-primary: {accent} !important;
  --ag-s-focus: {accent2} !important;
  --ag-s-switch-off: {rgba(fg, 0.25)} !important;
  --ag-s-ok: {c["color2"]} !important;
  --ag-s-warn: {c["color3"]} !important;
  --ag-s-err: {c["color1"]} !important;
  --ag-s-seg-bg: {tray} !important;
  --ag-s-seg-active: {raised} !important;
  --ag-s-chip-bg: {raised} !important;
  --ag-s-badge-bg: {raised} !important;
}}

/* Page backgrounds the variables do not reach: the settings modal's
   right pane and the main content body (conversation, Customizations
   page) keep the app's own charcoal unless painted directly. */
html[data-ag-preset][data-ag-theme-mode="dark"] body[data-agy-theme].dark :is([data-ag-settings-right-pane="1"], [data-testid="settings-sidebar"], [data-main-content-body], [data-side-panel-body]) {{
  background-color: {bg} !important;
}}

/* Page sheet/shell (Automations, Customizations): the app paints
   these itself and no codex rule covers them, so paint the sheet
   containers directly. */
html[data-ag-preset][data-ag-theme-mode="dark"] body[data-agy-theme].dark :is(.agy-sheet[data-sheet-inset], .agy-inset-shell, main) {{
  background-color: {bg} !important;
}}
"""
    OUT.write_text(css)
    print(f"wrote {OUT}")
    print(f"  Background: {bg}  Foreground: {fg}  Accent: {accent}")
    print("codex-theme daemon hot-reloads both -- no paste needed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

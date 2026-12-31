# nyarch-utilities

Small standalone utilities for Nyarch Linux (Arch-based, KDE Plasma).

## Contents

### Pywal / theming

- [`pywal/material-you-setup.sh`](#material-you-setupsh) — Material You theming stack for KDE
- [`pywal/sync-pywal-kitty.sh`](#sync-pywal-kittysh) — Pywal colors to kitty
- [`pywal/export-pywal-firefox-theme.py`](#export-pywal-firefox-themepy) — Pywal colors to a static Firefox theme
- [`pywal/sync-pywal-antigravity-native.py and sync-pywal-antigravity-codex.py`](#sync-pywal-antigravity-nativepy-and-sync-pywal-antigravity-codexpy) — Pywal colors to the Antigravity app (native / Codex)
- [`pywal/sync-pywal-ytm-rs.py`](#sync-pywal-ytm-rspy) — Pywal colors to ytm-rs

### Fonts

- [`fonts/install-misans.sh`](#install-misanssh) — MiSans as the system sans-serif
- [`fonts/install-sddm-misans-font.fish`](#install-sddm-misans-fontfish) — SDDM greeter to MiSans VF, 125% scale
- [`fonts/install-oneui-sans.sh`](#install-oneui-sanssh) — One UI Sans VF instead of MiSans VF

### System

- [`system/install-gnome-terminal-shim.sh`](#install-gnome-terminal-shimsh) — gnome-terminal to konsole / kitty shim
- [`system/install-doh.sh`](#install-dohsh) — System-wide DNS over HTTPS
- [`system/install-pacman-pkg.fish and install-pacman-pkg.sh`](#install-pacman-pkgfish-and-install-pacman-pkgsh) — Dolphin right-click: Install Package with Pacman
- [`system/set-fastfetch-logo.fish`](#set-fastfetch-logofish) — Point fastfetch logo at an image
- [`system/setup-cloudflare-warp.fish`](#setup-cloudflare-warpfish) — Cloudflare WARP client (team 1b1a6) + Amsterdam exit via Box 2
- [`system/nyarch-cleanup.fish`](#nyarch-cleanupfish) — Deep system cleanup, non-interactive (v3: pacman cache keep-1, journal 100M/7d, `~/.cache` + Gradle/Arduino/Discord cache, browser cache incl. `~/.cache`, Trash only >7 days by DeletionDate, orphans list-only, docker prune)

### Apps

- [`apps/fix-zalo-aur.fish`](#fix-zalo-aurfish) — Fix Zalo AUR 404 when upstream replaces the asset
- [`apps/install-ayugram-obs.fish`](#install-ayugram-obsfish) — AyuGram Desktop from the maintainer OBS repo
- [`apps/vsrustium-bin/PKGBUILD` and `apps/install-vsrustium.fish`](#vsrustium-bin-pkgbuild-and-install-vsrustiumfish) — VSRustium / RSCode (VS Code rebuilt in Rust) as a normal pacman package
- [`apps/install-equicord-phoenix.fish`](#install-equicord-phoenixfish) — Equicord-2 devbuild loader for Discord Phoenix + launcher
- [`apps/update-ytm-rs-nightly.fish`](#update-ytm-rs-nightlyfish) — Aeri, formerly ytm-rs (newest stable or nightly) as a pacman package, straight from `grapedjuice/aeri` releases

## Layout

```
fonts/   install-misans.sh, install-sddm-misans-font.fish,
         install-oneui-sans.sh
pywal/   material-you-setup.sh, export-pywal-firefox-theme.py,
         sync-pywal-{kitty,ytm-rs,antigravity-native,antigravity-codex},
         install-pywal-{antigravity,ytm-rs}-hook.fish
system/  install-doh.sh, install-gnome-terminal-shim.sh,
         install-pacman-pkg.fish/.sh, set-fastfetch-logo.fish,
         setup-cloudflare-warp.fish, nyarch-cleanup.fish
apps/    fix-zalo-aur.fish/.sh, install-ayugram-obs.fish,
         install-vsrustium.fish, vsrustium-bin/ (PKGBUILD + .SRCINFO),
         install-equicord-phoenix.fish, update-ytm-rs-nightly.fish
```

## After the 2026-12-01 move

Scripts moved from the repo root into `fonts/`, `pywal/`, `system/` and
`apps/` (commit history kept with `git mv`). If you cloned before the move,
update the wallpaper hook, which still points at the old flat paths — one
command fixes it in place (the two hook installers below do the same
correction automatically when re-run):

```fish
sed -i 's|/home/dh6k/nyarch-utilities/sync-pywal-|/home/dh6k/nyarch-utilities/pywal/sync-pywal-|g' ~/.config/kde-material-you-colors/config.conf
grep ^on_change_hook ~/.config/kde-material-you-colors/config.conf
```

Or re-run the installers from their new locations:

```fish
fish ~/nyarch-utilities/pywal/install-pywal-antigravity-hook.fish
fish ~/nyarch-utilities/pywal/install-pywal-ytm-rs-hook.fish
```

## material-you-setup.sh

One-shot setup + self-maintaining Material You theming stack for KDE Plasma.

### What it does

1. Installs `kde-material-you-colors`, `adwaita-material-you` (AUR) and `inotify-tools` (repo) via paru/yay
2. Patches both tools for `materialyoucolor` v3 compatibility (3 spots, idempotent)
3. Sets up a wallpaper watcher: re-runs `adwmu` automatically when the Plasma wallpaper changes (systemd user service + inotify)
4. Installs itself to `/usr/local/bin` and drops a pacman hook that re-applies the patches after every relevant package update

### Usage

```bash
git clone https://github.com/dh6k/nyarch-utilities.git
cd nyarch-utilities
chmod +x pywal/material-you-setup.sh
./pywal/material-you-setup.sh [--scheme dark|light] [--variant V]  # full setup — run AS YOUR USER (no sudo)
# V: default | vibrant | expressive | "fruit salad" | muted
# (--variant chỉ là fallback; xem "Settings sync" bên dưới)
```

### Settings sync

The wallpaper hook doesn't just watch for wallpaper changes — it also watches
`~/.config/kde-material-you-colors/config.conf` and syncs the widget's
**Color scheme** selection to `adwmu`'s `-V` variant:

| Widget scheme | adwmu variant |
|---|---|
| Vibrant, Rainbow | `vibrant` |
| Expressive | `expressive` |
| FruitSalad | `fruit salad` |
| Monochrome | `muted` |
| Content, Fidelity, Neutral, TonalSpot | `default` |

So picking "Vibrant" in the widget (like in the screenshot) automatically
re-applies the GTK theme with `-V vibrant` — no manual flags needed.
`--variant` is only used as a fallback when the widget's config can't be read.

Patch-only mode (used by the pacman hook, or re-run manually after updates):

```bash
sudo ./pywal/material-you-setup.sh --patch-only
```

### Why the patches?

`kde-material-you-colors` and `adwaita-material-you` were written against the
`materialyoucolor` v2 API. v3 is a breaking rewrite:

| # | File | v2 → v3 change |
|---|------|----------------|
| 1 | `kde_material_you_colors/utils/extra_image_utils.py` | `ScoreOptions` dropped the `dislike_filter` kwarg |
| 2 | `kde_material_you_colors/utils/m3_scheme_utils.py` | `palette.tone(x)` now returns an ARGB int directly instead of an RGBA list |
| 3 | `adwmu` (`adwaita-material-you/main.py`) | `Scheme.dark(argb).props` values are ARGB ints now, not RGBA lists |

All patches are idempotent — if upstream ever fixes v3 support properly,
re-running the script is a safe no-op.

### Requirements

- Arch-based distro with KDE Plasma
- `paru` or `yay`
- `python-materialyoucolor3` (pulled in automatically as a dependency)

## sync-pywal-kitty.sh

Sync pywal16 colors to kitty, in three steps:

1. `wal -i <wallpaper> -n` generates the palette into
   `~/.cache/wal/colors-kitty.conf` (`-n` = skip setting the wallpaper,
   Plasma owns it on Nyarch)
2. `~/.config/kitty/kitty.conf` gains, as its last line,
   `include ~/.cache/wal/colors-kitty.conf` — so new kitty windows open
   with the new colors
3. Running kitty windows get the colors live via
   `kitty @ set-colors --all --configured ~/.cache/wal/colors-kitty.conf`

"pywal" here is pywal16 (`python-pywal16` from the AUR, binary still `wal`);
the original `python-pywal` is dead and gone from the repos.

### Usage

```bash
chmod +x pywal/sync-pywal-kitty.sh
./pywal/sync-pywal-kitty.sh ~/Pictures/wallpaper.jpg
./pywal/sync-pywal-kitty.sh ~/Pictures/wallpaper.jpg --backend colorthief --light
./pywal/sync-pywal-kitty.sh ~/Pictures/wallpaper.jpg --opacity 0.85
./pywal/sync-pywal-kitty.sh --restore   # after reboot/login, re-apply the last scheme
./pywal/sync-pywal-kitty.sh --check     # report wal/kitty/include state, change nothing
./pywal/sync-pywal-kitty.sh --dry-run ~/Pictures/wallpaper.jpg
```

Options: `--backend <name>`, `--light`, `--saturate <0.0-1.0>`,
`--opacity <0.0-1.0>`, `--set-wallpaper` (let wal set the wallpaper too —
off by default), `--no-reload`, `--install-deps` (install `python-pywal16`
via paru/yay if `wal` is missing), `--enable-remote-control`, `--restore`,
`--check`, `--dry-run`, `-h` / `--help`.

### Notes

- Live reload only reaches kitty when the script runs **inside a kitty
  window**, when `KITTY_LISTEN_ON` is set, or when a listen socket exists.
  Otherwise running windows keep the old colors until Ctrl+Shift+F5
  (reload config) or a restart — new windows are fine either way, and the
  script says so instead of failing.
- Transparency has a trap: pywal16's kitty template emits its own
  `background_opacity {background.alpha_dec}` line, and alpha defaults to
  100 — so `~/.cache/wal/colors-kitty.conf` contains
  `background_opacity 1.0`. Kitty takes the last setting in the file, so
  an opacity line sitting above the `include` is silently overridden by
  the template (this is what turned a 0.82 kitty opaque after the first
  sync). The script therefore always puts `background_opacity` AFTER the
  include line: `--opacity <0.0-1.0>` writes it there, and a plain sync
  moves any opacity you already had to after the include instead of
  letting the template stomp it. `wal -a` is not a durable fix — the
  colors here come from KDE Material You Colors ("Apply to Pywal"), which
  rewrites `colors.json` with alpha 100 on every wallpaper change. `--check`
  shows both the template's opacity and the effective one in `kitty.conf`.
  `--opacity` also enables `dynamic_background_opacity yes`, so running
  windows can take the new value live via
  `kitty @ set-background-opacity --all <v>` (fallback:
  `kitty @ load-config`). That live call only works if remote control was
  already on when the running kitty started; otherwise the value still
  applies on the next Ctrl+Shift+F5 / new window.
- `--enable-remote-control` appends `allow_remote_control socket-only` +
  `listen_on unix:/tmp/kitty` to `kitty.conf`, so later runs from Konsole,
  a hook, or autostart can live-reload kitty too. It needs a kitty restart
  (`listen_on` is not reloadable), and it is opt-in on purpose: any local
  process that can reach the socket can then control kitty.
- The include is appended last on purpose: color settings above it are
  overridden by pywal, and the script never comments out your own colors.
  `kitty.conf` is backed up (timestamped `.bak.*`) before any edit, and
  re-running is idempotent — no duplicate lines.
- This is a different palette from the Material You stack
  (`material-you-setup.sh` / adwmu does GTK): pywal's 16 colors go to
  kitty only, adwmu keeps doing GTK. To auto-sync on wallpaper change,
  call this script with the new wallpaper from wherever the wallpaper
  changes (e.g. one line in the adwmu wallpaper hook — note that file is
  regenerated by `material-you-setup.sh`, so the line would need
  re-adding after re-running setup).
- Verified on the VM only, with stub `wal`/`kitty` binaries in a fake
  `$HOME` (generate, include idempotent, `--restore`, `--check`,
  `--dry-run` changing nothing, remote-control lines, missing-wallpaper
  and missing-`wal` errors all pass); not yet run with real pywal16 /
  kitty on a Nyarch machine.

## export-pywal-firefox-theme.py

Export pywal16 colors to a static Firefox theme (`.xpi`), so Firefox
loads the colors natively at startup — no extension, daemon, or Python
spawn in the path, and no flash of the default theme while Pywalfox
fetches.

It reads `~/.cache/wal/colors.json` (pywal16 format, also what KDE
Material You Colors writes with "Apply to Pywal") and builds a
`manifest.json` (MV2, `theme` + `dark_theme` with the same colors, so
the chosen mode stays put regardless of the OS color scheme) using the
same palette → browser-color mapping as Pywalfox's default dark/light
templates — including the extended colors 16/18/19 computed with
Pywalfox's `changeLuminance`. The `.xpi` is just that manifest zipped
at the root. The version auto-bumps from the current time, so Firefox
accepts reinstalling over the previous build.

### Usage

```bash
chmod +x pywal/export-pywal-firefox-theme.py
./pywal/export-pywal-firefox-theme.py -o ~/pywal-theme.xpi
./pywal/export-pywal-firefox-theme.py --light -o ~/pywal-theme-light.xpi
./pywal/export-pywal-firefox-theme.py --dry-run   # print manifest.json, write nothing
./pywal/export-pywal-firefox-theme.py --manifest-only -o ~/pywal-theme   # manifest.json for about:debugging testing
```

Options: `--colors <path>`, `--mode dark|light` (`--light` shorthand),
`--name`, `--id` (keep stable across regenerations, default
`pywal-theme@dh6k.local`), `--version`, `--manifest-only`, `--dry-run`.

### Install

The `.xpi` is unsigned, so permanent install only works on Developer
Edition / Nightly / ESR:

1. `about:config` → `xpinstall.signatures.required` = `false`
2. `about:addons` → gear icon → Install Add-on From File → pick the `.xpi`
3. Disable Pywalfox while the static theme is active — its next fetch /
   `pywalfox update` would overwrite the static theme via the Theme API.

### Notes

- A static theme is a snapshot: it does not follow `colors.json`.
  Re-run the script on every wallpaper change.
- It only colors the browser UI. Pywalfox extras — DuckDuckGo theme,
  Dark Reader integration, extension pages, userChrome/userContent CSS —
  are not part of a static theme.
- Verified on the VM only, with a sample `colors.json` (dark:
  `frame #110020`, `toolbar`/`tab_selected #260048`; light:
  `frame #dcd3dc`); not yet installed in a real Firefox.

## sync-pywal-antigravity-native.py and sync-pywal-antigravity-codex.py

Pywal colors to the Antigravity **desktop app** (2.0 app, AUR
`antigravity`) — not the IDE, which takes VS Code themes and is a
different target. Both scripts read `~/.cache/wal/colors.json` as
written by KDE Material You Colors (`pywal=True`); never run `wal -i`
by hand, it would generate a different palette and be overwritten
anyway.

- `sync-pywal-antigravity-native.py` (verified on Nyarch, 2026-11-27):
  prints the 3 custom colors for Settings → Appearance
  (Background = `special.background`, Foreground =
  `special.foreground`, Accent = `colors.color4`) and sends a desktop
  notification with the same 3 values. The running app does not reload
  external edits, so the 3 values have to be pasted by hand on every
  wallpaper change.
- `sync-pywal-antigravity-codex.py` (not yet tested on a real machine):
  writes the palette into `~/.gemini/antigravity/codex-theme/user/` in
  both of the theme engine's own override paths — `themeVars` in
  `config.json` (plus `modules.customCss = true`, `preset =
  "codex-dark"`, other keys preserved) and `custom.css` — which the
  [antigravity-codex-theme](https://github.com/nkjDSLcvanv/antigravity-codex-theme)
  daemon hot-reloads live, no paste. Install that first, theme module
  only: `node install.mjs install --only theme` (needs Node >= 22.13,
  supports Antigravity 2.30.x–2.35.2+ on Linux), then turn ON "Codex
  Light & Dark Theme" in Settings → Codex Theme. Two earlier versions
  changed nothing on a real machine, for two separate reasons:
  `custom.css` alone is never injected (`--only theme` leaves the
  `customCss` module off), and plain `:root` variables lose to the
  Codex dark theme's own `!important` block on
  `html[data-ag-theme-mode="dark"] body` — so v3 declares the same
  variables on higher-specificity selectors and also overrides the
  theme's hardcoded surfaces (composer, selected sidebar row,
  markdown). v3 recolored the sidebar, the conversation and the send
  button; v4 additionally overrides the settings panel's own
  `--ag-s-*` variables (the dark palette hardcodes them in
  `45-settings-ui.css`, e.g. `--ag-s-primary: #2C67C5`) and paints
  the settings right pane and the main content body directly,
  which fixed the Settings dialog. v5 paints the page sheet/shell
  containers (Automations, Customizations) directly -- tested
  2026-11-27, those two pages still stay charcoal: they render in
  a frame the daemon never injects into, so the Codex route has a
  hard ceiling and cannot match the native theme everywhere.
  Recommended setup: turn the theme toggle OFF and use the native
  script below, with `install-pywal-antigravity-hook.fish` (run
  once) wiring it to KDE Material You Colors' `on_change_hook` so
  every wallpaper change pops a notification with the 3 values to
  paste. Turning the theme OFF restores the native Appearance
  colors.
  BetterGravity is NOT used here: its installer detected 2.12.2
  against the real 2.35.1 and patched the wrong place.

### Usage

```bash
python3 pywal/sync-pywal-antigravity-native.py   # print + notify the 3 hex values
python3 pywal/sync-pywal-antigravity-codex.py    # rewrite codex-theme custom.css
```

Auto-sync on wallpaper change via `on_change_hook` in
`~/.config/kde-material-you-colors/config.conf`, `[CUSTOM]` section
(use an absolute path — the hook may not expand `~`):

```ini
on_change_hook = python3 /home/dh6k/nyarch-utilities/pywal/sync-pywal-antigravity-codex.py
```

Point the hook at the native script instead if codex-theme is not
installed. Restart the Material You daemon once after editing the
config so it picks the hook up.

## sync-pywal-ytm-rs.py

Pywal colors to ytm-rs (grapedjuice/ytm-rs, native YouTube Music
desktop app). It reads `~/.cache/wal/colors.json` as written by KDE
Material You Colors (`pywal=True`; never run `wal -i` by hand) and
writes `~/.local/share/ytm-rs/theme.conf` (or
`$XDG_DATA_HOME/ytm-rs/theme.conf`). Format verified against
upstream `src/theme.rs` (`FileTheme::parse`): one `name = #rrggbb`
per line, slots `accent` / `background` / `surface` / `menu` /
`text` / `text-dim` / `text-faint`. Mapping:

| theme.conf | pywal |
|---|---|
| `background` | `special.background` |
| `text` | `special.foreground` |
| `accent` | `colors.color4` (same accent as the Antigravity native script) |
| `surface` / `menu` | background mixed toward text, 6% / 11% |
| `text-dim` / `text-faint` | text mixed toward background, 28% / 50% |

The surface/menu/dim ratios are the same ones upstream
`FileTheme::filled()` uses to derive missing slots, so `--minimal`
(writing only accent/background/text and letting ytm-rs mix the
rest) gives the identical result with a shorter file. The write is
atomic (temp file + rename), since ytm-rs re-reads `theme.conf`
every ~2s, and a second run with unchanged colors is a no-op. A
desktop notification carries the 3 main values.

In ytm-rs, pick Settings → Appearance → Accent colour → From file
once; after that the app follows the file live, no restart.

### Usage

```bash
python3 pywal/sync-pywal-ytm-rs.py                        # full 7-slot theme.conf
python3 pywal/sync-pywal-ytm-rs.py --dry-run              # print, write nothing
python3 pywal/sync-pywal-ytm-rs.py --minimal              # accent/background/text only
python3 pywal/sync-pywal-ytm-rs.py --accent-color 6       # cyan accent instead of color4
python3 pywal/sync-pywal-ytm-rs.py --accent '#e095ce'     # explicit accent hex
```

Auto-sync on wallpaper change: there is only one
`on_change_hook`, already taken by the Antigravity script, so
`install-pywal-ytm-rs-hook.fish` (run once) *appends* this script
to the existing hook with `;` instead of replacing it (Material
You runs the hook with `shell=True`, so chaining works; running
the installer twice is a no-op). Tested with a fake `HOME` /
palette on 2026-11-30 — full, minimal, list-format `colors.json`,
missing-file and bad-accent paths all behave; not yet run on a
real Nyarch machine with ytm-rs installed.

## install-misans.sh

Install MiSans (Xiaomi HyperOS font, downloaded from
https://hyperos.mi.com/font/en/download/) as the system-wide sans-serif
for every language, including CJK — and fix the common fallback trap
where Japanese / Simplified Chinese fall back to `AR PL New Sung`
(thin Song/Ming serif, hard to read at UI sizes) instead of a clean sans.

### What it does

1. Extracts every `.ttf`/`.otf` from the given MiSans zip(s) to
   `~/.local/share/fonts/MiSans` (per-user, no sudo needed for install)
2. Backs up an existing `~/.config/fontconfig/fonts.conf` with a
   timestamp, then writes a new one: MiSans VF first for `sans-serif`,
   static MiSans second, Noto kept behind it as fallback
3. Adds strong per-language prepends, VF first:
   `ja` -> MiSans VF + MiSans + Noto Sans CJK JP,
   `ko` -> MiSans VF + MiSans + Noto Sans CJK KR,
   `zh-cn` -> MiSans VF + MiSans + Noto Sans CJK SC,
   `zh-tw`/`zh-hk` -> MiSans TC VF + MiSans TC + Noto Sans CJK TC
4. Sets rendering in the same `fonts.conf`, verified on the
   author's 15.6" Nyarch laptop: anti-aliasing on,
   `hintstyle: hintslight`, `rgba: none`, `lcdfilter: lcdnone`
   (grayscale anti-aliasing, no subpixel)
5. Syncs the matching KDE Xft settings (`XftAntialias`,
   `XftHintStyle`, `XftSubPixel` in `kdeglobals`, via `kwriteconfig6`
   when available), rebuilds the font cache, and prints the first
   `fc-match` per language plus the rendering actually applied

### Usage

```bash
chmod +x fonts/install-misans.sh
./fonts/install-misans.sh ~/Downloads/MiSans.zip
# multiple zips at once, e.g. MiSans + MiSans TC:
./fonts/install-misans.sh ~/Downloads/MiSans.zip ~/Downloads/MiSans-TC.zip
```

Then restart apps that were already open (no reboot needed), and in
KDE set System Settings > Appearance > Fonts to MiSans VF so apps asking
for the UI font get it directly instead of only via fallback.

### Notes

- MiSans Global is split into separate files (MiSans, MiSans TC,
  MiSans L3, MiSans Latin, ...). MiSans Latin alone covers no CJK,
  so downloading only that file will not change CJK rendering.
- MiSans L3 covers only rare characters (GB 18030-2022 Level 3) and
  does not include the common Level 1+2 set — never put it first
  on its own.
- Japanese / Korean coverage of the downloaded file is not
  guaranteed. That is why Noto is kept as fallback: a glyph MiSans
  does not have falls through to Noto, not to tofu or AR PL New Sung.
- Check the result with `fc-match "sans-serif:lang=ja"`,
  `fc-match "sans-serif:lang=ko"`, `fc-match "sans-serif:lang=zh-cn"`.
- VF first: `MiSans VF` is the variable font for Simplified
  Chinese, `MiSans TC VF` for Traditional Chinese. Static MiSans /
  MiSans TC stay second in case a glyph is missing from the VF.
  Noto CJK variable-font packages share the same family names as
  the static ones, so they cannot be forced by name alone — if the
  VF package is installed instead of the static one, that VF will
  be used automatically under the same name. [Unverified on the
  author's machine: check with `fc-list | grep -i "CJK"` to see
  which families are actually installed there.]
- Rendering tuning: `rgba: rgb` + `hintmedium` was tried first
  and looked bad on the author's machine (colour fringing /
  uneven strokes at 11pt), and `hintmedium` + `rgba: none` still
  looked bad — `hintslight` + `rgba: none` is the combination that
  looks clean, so that is the default here. Do not "improve" it
  back to `rgb`/`medium` without re-testing on the real machine.
  Verify with `fc-match -v "sans-serif" | grep -E "rgba:|hintstyle:"`
  — it should show `hintstyle: 1` (= hintslight) and `rgba: 5` (= none).
  Do not tick KDE's "Exclude range from anti-aliasing"
  with the default 8-15pt range: UI fonts at 9-11pt sit inside it,
  so it would switch anti-aliasing off exactly for the UI.

## install-sddm-misans-font.fish

Sync the SDDM greeter (breeze theme, X11) to MiSans VF and to
125% scale, matching the KDE UI font and Plasma scale set by
`install-misans.sh`.

SDDM runs before login, so it does not read `~/.local/share/fonts`
or the user's `kdeglobals`. It only reads system-wide fonts and its
own config. This script therefore:

1. Copies MiSans fonts from `~/.local/share/fonts/MiSans` to
   `/usr/share/fonts/MiSans` (system-wide, so SDDM/root can see them)
2. Copies `~/.config/fontconfig/fonts.conf` to
   `/etc/fonts/local.conf` (system-wide rendering + VF-first prefer,
   backing up an existing file with a timestamp)
3. Rebuilds the font cache and verifies `MiSans VF` is visible
   system-wide with `fc-list`
4. Writes `/etc/sddm.conf.d/99-font.conf` with
   `[Theme] Font=MiSans VF` (a separate drop-in, sorted after
   `kde_settings.conf`, so KDE rewriting that file does not
   silently drop the font setting)
5. Writes `/etc/sddm.conf.d/99-hidpi.conf` with 125% scale for the
   X11 greeter:
   `[General] GreeterEnvironment=QT_AUTO_SCREEN_SCALE_FACTOR=0,QT_SCALE_FACTOR=1.25,QT_FONT_DPI=96`
   plus `[X11] ServerArguments=-nolisten tcp` and `EnableHiDPI=true`.
   Verified on the author's machine (2026-10-30): X `ServerArguments`
   with `-dpi 120` alone did NOT scale the Qt6 greeter (X still ran
   with `-dpi 120`, the greeter still looked 100%); the Qt scale
   factor above is what actually scaled it to 125%, and removing
   `-dpi 120` afterwards kept 125%, so this script does not use
   `-dpi 120` at all. Change `QT_SCALE_FACTOR` if the Plasma scale
   changes from 125%.

Requires `install-misans.sh` to have been run first with
`MiSans.zip`, so the per-user fonts and `fonts.conf` exist.

### Usage (fish)

```fish
fish fonts/install-sddm-misans-font.fish
# or, after chmod +x:
./fonts/install-sddm-misans-font.fish
```

The script does NOT restart SDDM (that would log out the current
session). Preview first, without logging out:

```bash
sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/breeze
```

Then logout or reboot to see the real greeter. Note: this syncs
the font family (MiSans VF), not the size — greeter font size
comes from the theme, not from KDE's 11pt UI font. Also note:
`--test-mode` runs inside the current session, so it does NOT
reflect the greeter's real scale; only a logout/reboot to the
real greeter verifies the 125% scale.

## install-oneui-sans.sh

Install One UI Sans VF (Samsung, `OneUISans-VF.ttf` from the dm3q
firmware dump on dumps.tadiphone.dev) as the system sans-serif
**instead of** MiSans VF. Counterpart of `install-misans.sh`: same
rendering defaults, same backup-then-overwrite `fonts.conf`, and
MiSans is demoted to last-resort fallback instead of deleted, so
reverting is just re-running `install-misans.sh`.

### The family-name trap

The file is `OneUISans-VF.ttf`, but the family inside it is
**`One UI Sans APP VF`** (verified with `fc-scan`). There is no
family called `One UI Sans VF` or `OneUISansVF` in this file —
putting either name in `fonts.conf` or KDE silently falls back to
the next font and looks like the script did nothing. It is a
variable font, `wght` 100–900, named instances 100 Hairline to
900 Black, default 400 Regular.

Coverage, verified from the cmap: Latin including full Vietnamese,
Greek, Cyrillic — and **zero** CJK / Hangul / kana / Arabic / Thai.
Unlike MiSans it cannot cover CJK at all, so this script puts
Noto Sans CJK first for `ja`/`ko`/`zh-*` (MiSans VF behind it as
glyph fallback) and One UI Sans first for everything else,
Vietnamese explicitly included.

### What it does

1. Downloads the font from the dm3q dump and refuses it if the
   sha256 does not match the pinned value (verified 2026-12-22);
   or takes a local `.ttf` path instead (hash mismatch then only
   warns, in case it is a newer dump). Either way the family name
   is checked with `fc-scan` before anything is written.
2. Installs to `~/.local/share/fonts/OneUISans/OneUISans-VF.ttf`
   (per-user, no sudo).
3. Backs up `~/.config/fontconfig/fonts.conf` with a timestamp,
   then writes a new one: One UI Sans APP VF first for
   `sans-serif`, Noto Sans + Noto Sans CJK behind it, MiSans VF /
   MiSans TC VF last; per-language strong prepends `vi` → One UI
   Sans, `ja`/`ko`/`zh-cn`/`zh-tw`/`zh-hk` → matching Noto CJK;
   rendering identical to `install-misans.sh` (`hintslight`,
   `rgba: none`, `lcdfilter: lcdnone`) so the only variable
   changing is the typeface.
4. Rebuilds the font cache and prints `fc-match` per language
   (`vi` should name One UI Sans APP VF, CJK languages Noto),
   regular vs bold instance, and the rendering actually applied.
5. Swaps KDE over: backs up `kdeglobals`, then sets family and
   canonical size in the `font` / `menuFont` / `toolBarFont` /
   `smallFont` / `activeFont` Qt font strings (`MiSans VF` →
   `One UI Sans APP VF`, weight encoding kept), syncs GTK/GNOME
   interface fonts, and syncs the Xft keys. Sizes are **11.5pt UI /
   9.5pt small**, not MiSans's 11/9: One UI Sans draws smaller in
   the same em (x-height 510, cap height 711 per 1000 units vs
   MiSans VF 530 / 740, measured from both files), so at 11pt it
   looks ~4% smaller. `install-misans.sh` sets 11/9 back, so
   switching either way needs no manual size fix. Mono/fixed
   sizes are left alone.
6. Swaps Plasma widget fonts too: widgets like the digital clock
   (`fontFamily` with `autoFontAndSize=false`) and KVitals pin a
   family name per applet in
   `~/.config/plasma-org.kde.plasma.desktop-appletsrc`, so they
   ignore `kdeglobals` and stay MiSans (found 2026-12-23). The
   script backs `appletsrc` up, stops `plasmashell` (it rewrites
   the file from memory on exit, silently reverting edits made
   under it), replaces MiSans with One UI Sans APP VF, and starts
   the shell again — panel blinks out for a few seconds. If the
   shell cannot be stopped, it leaves the file alone and prints
   the manual route instead.
7. With `--sddm`, also syncs the greeter like
   `install-sddm-misans-font.fish`: font to
   `/usr/share/fonts/OneUISans`, `fonts.conf` to
   `/etc/fonts/local.conf` (timestamped backup), and
   `/etc/sddm.conf.d/99-font.conf` with
   `[Theme] Font=One UI Sans APP VF`. The `99-hidpi.conf` scale
   file is left untouched. SDDM is not restarted.

### Usage

```bash
./fonts/install-oneui-sans.sh --dry-run   # print plan, change nothing
./fonts/install-oneui-sans.sh             # download + apply (user only)
./fonts/install-oneui-sans.sh --sddm      # also sync SDDM greeter
./fonts/install-oneui-sans.sh ~/Downloads/OneUISans-VF.ttf
```

Then restart open apps; the KDE UI font and Xft settings may need
a logout/login. Revert with
`./fonts/install-misans.sh ~/Downloads/MiSans.zip` (plus
`fish fonts/install-sddm-misans-font.fish` if `--sddm` was used).

### Notes

- Anything else that hard-codes the MiSans family name — browser
  font-forcing extensions, per-app font settings — keeps using
  MiSans until that setting is changed too. This script moves
  fontconfig + KDE + Plasma widget fonts (+ SDDM with `--sddm`).
- Mixed-language pages follow the page language: a `lang=ja`
  pattern resolves Latin glyphs from Noto Sans CJK JP first, not
  One UI Sans. Same trade-off the MiSans script made, other font.
- No double hyphen inside the XML comments in the generated
  `fonts.conf`: XML forbids it, fontconfig then rejects the whole
  file and every match silently falls back to Noto.

## install-gnome-terminal-shim.sh

`gnome-terminal` → `konsole` / `kitty` compatibility shim (+ auto-accept).

Nyarch Updater (flatpak `moe.nyarchlinux.updater`) hardcodes `gnome-terminal`
when spawning update commands via `flatpak-spawn --host`:

```
gnome-terminal -- bash -c "<updateCmd> ; echo Done - Press enter to exit; read _"
```

If you migrated GNOME → KDE and removed `gnome-terminal`, every update fails
with a generic "An error occurred during the update process".

This script installs `/usr/local/bin/gnome-terminal`, a shim that translates
the call to the terminal you pick and rewrites known update commands to
auto-accept prompts:

| Command | Rewritten to |
|---|---|
| `paru\|yay\|pikaur\|trizen -Sua` | append `--noconfirm` |
| `pacman -Syu` | append `--noconfirm` |
| `flatpak update` | append `-y` |

Anything else passes through untouched.

With `--after-update '<cmd>'` the shim additionally chains `<cmd>` with
`&&` after every known update command — Arch, AUR and Flatpak buttons
alike — so something none of the three knows about can ride along with
whichever update you click. The motivating case is Aeri
(`apps/update-ytm-rs-nightly.fish`): a pacman package released directly
by upstream, invisible to Arch/AUR/Flatpak updates. `--with-aeri` is
the shortcut for exactly that. `&&` means the extra command is skipped
if the main update fails; on Arch/Flatpak it is chained before the
`; echo Done ...; read _` pause so its output stays readable, and on
AUR (which has no pause) one is appended. If the update command
already contains `<cmd>` — e.g. you chained it by hand in Nyarch
Updater's System Update Command setting — it is not chained twice;
pick one place, not both.

### Usage

```bash
chmod +x system/install-gnome-terminal-shim.sh
./system/install-gnome-terminal-shim.sh                       # konsole + auto-accept (default, unchanged)
./system/install-gnome-terminal-shim.sh --terminal kitty     # kitty + auto-accept
./system/install-gnome-terminal-shim.sh --kitty --no-auto-accept  # kitty, plain pass-through
./system/install-gnome-terminal-shim.sh --with-aeri          # Aeri updater rides along with every update
./system/install-gnome-terminal-shim.sh --after-update 'fish ~/x.fish'  # any command instead
./system/install-gnome-terminal-shim.sh --dry-run --terminal kitty  # preview the shim, change nothing
./system/install-gnome-terminal-shim.sh --uninstall          # remove the shim
```

Options: `--terminal <kitty|konsole>` (also `--kitty` / `--konsole` shortcuts;
omitted on reinstall, the existing shim's terminal is kept),
`--no-auto-accept` / `--auto-accept`, `--after-update <cmd>` / `--with-aeri`,
`--dry-run`, `--uninstall`, `-h` / `--help`.

### Notes

- kitty and konsole take the command differently, and the shim handles that:
  konsole needs `konsole -e <cmd>`, kitty takes the program directly
  (`kitty <cmd>`, no `-e` — `kitty [options] [program-to-run ...]`).
  Using `-e` with kitty would break the call.
- `--noconfirm` on AUR helpers skips the PKGBUILD diff review — the main AUR
  safety net. Your machine, your call.
- The sudo password is still prompted as usual; this only auto-accepts Y/n prompts.
- `--uninstall` only removes the file if it contains the shim marker, so it
  refuses to delete a real `gnome-terminal` if you reinstalled one later.
- Tip: Nyarch Updater's *system* update command doesn't need the shim — it's a
  GSettings key (`system-update-command`) editable right in the app's Settings UI.
  Set it to `sudo pacman -Syu --noconfirm` directly.
- Kitty variant verified on the VM only with stub terminals (argv translation
  + `--noconfirm`/`-y` rewrite pass for both kitty and konsole); not yet run
  against the real Nyarch Updater on a Nyarch machine.
- 2026-12-31: `--after-update` / `--with-aeri` added so the Aeri updater
  rides along with the Arch, AUR and Flatpak buttons alike, plus
  keep-existing-terminal on reinstall. Verified on the VM with stub
  kitty/konsole against the exact command shapes in NyarchUpdater's
  source (`window.js`: `sudo pacman -Syu ; echo Done...`,
  `sudo flatpak update ; echo Done...`; `aur.js`: bare `paru -Sua`):
  all three get `&& fish ~/nyarch-utilities/apps/update-ytm-rs-nightly.fish`
  chained (before the Done pause, or with a pause appended for AUR),
  an already-chained System Update Command is not chained twice,
  unrelated commands pass through untouched, `--no-auto-accept` and a
  custom `--after-update` containing a quote both work, and reinstall
  without `--terminal` keeps kitty. Not yet installed/run on the real
  Nyarch machine.

## install-doh.sh

System-wide DNS over HTTPS (DoH) for every app, not just the browser.

`systemd-resolved` does NOT support DoH natively (only DoT), so this
script wires it through `dnscrypt-proxy`:

```
apps -> systemd-resolved (127.0.0.53) -> dnscrypt-proxy (127.0.0.1:53)
     -> upstream DoH over https://<your-host>/dns-query (port 443)
```

### What it does

1. Installs `dnscrypt-proxy` via pacman
2. Turns the DoH URL you give into a DNS stamp (`sdns://...`) for
   dnscrypt-proxy's `[static]` section. The stamp generator is pure
   bash + `base64` (no python), and was verified against the published
   Cloudflare / Quad9 stamps. The stamp carries an empty `addr` on
   purpose: baking one IP at install time freezes it, and a stale /
   hijacked answer would break DoH afterwards. dnscrypt-proxy resolves
   the hostname at runtime through `bootstrap_resolvers`
   (8.8.8.8:53, 1.1.1.1:53, bootstrap only -- real queries still
   go over DoH). dnscrypt-proxy 2.1 renamed the old
   `fallback_resolver` key to `bootstrap_resolvers`; the old name
   is rejected with `[FATAL] Unsupported key` on 2.1.20
3. Writes `/etc/dnscrypt-proxy/dnscrypt-proxy.toml` (backing up the
   old one with a timestamp) with `listen_addresses = 127.0.0.1:53`,
   `doh_servers = true`, `require_dnssec = true`, and validates it
   with `dnscrypt-proxy -check` before starting anything
4. Writes `/etc/systemd/resolved.conf.d/dnscrypt-proxy.conf` with
   `DNS=127.0.0.1`, an intentionally empty `FallbackDNS` (fail closed
   instead of leaking plain DNS if the proxy is down), and
   `Domains=~.` so every domain routes through the proxy even when
   NetworkManager pushes per-link DNS
5. Starts `dnscrypt-proxy.service` (socket activation off -- the
   service binds 127.0.0.1:53 itself), restarts `systemd-resolved`,
   and verifies with `resolvectl query archlinux.org`. On a failed
   verification it restores the backups automatically

### Usage

```bash
chmod +x system/install-doh.sh
./system/install-doh.sh https://dns.cloudflare.com/dns-query
./system/install-doh.sh https://dns.nextdns.io/<your-id>   # NextDNS, no /dns-query suffix
./system/install-doh.sh cloudflare|quad9|google|adguard   # preset
./system/install-doh.sh                                    # prompt interactively
./system/install-doh.sh --dry-run <url-or-preset>          # print the generated config, change nothing
./system/install-doh.sh --check                            # verify the current setup
./system/install-doh.sh --uninstall                        # remove the drop-in, stop the proxy, restore DNS
```

### Notes

- DoH only hides the DNS query contents. It does NOT hide the
  destination IP / SNI of your connections; for that you need a VPN
  or Tor, not DoH.
- The stamp claims DNSSEC only (`props=1`). NoLog / NoFilter are
  not claimed for an arbitrary URL, since the provider's
  logging/filtering policy is unknown.
- This script does NOT touch Firefox / Helium DoH settings -- those
  are per-browser and independent. System DoH already covers the
  browser unless the browser is set to its own DoH resolver.
- `dnscrypt-proxy` is NOT tested on this VM (it is Arch-only tooling);
  run `--dry-run` first, then test on the real Nyarch machine with
  `./system/install-doh.sh --check` and `journalctl -u dnscrypt-proxy`
  (look for `OK (DoH)`).

## install-pacman-pkg.fish and install-pacman-pkg.sh

Add "Install Package with Pacman" to Dolphin (KDE Plasma)'s
right-click menu for local pacman packages (`.pkg.tar.zst` /
`.pkg.tar.xz`).

It writes `install-pacman-pkg.desktop` to both places Dolphin on
KDE Plasma reads service menus from
(`~/.local/share/kio/servicemenus` and
`~/.local/share/kservices5/ServiceMenus`). Right-clicking a package
then offers "Install Package with Pacman", which opens konsole and
runs `sudo pacman -U <file>`.

### Usage

```fish
fish system/install-pacman-pkg.fish
```

Bash version, same result, for machines without fish:
`install-pacman-pkg.sh` (`bash system/install-pacman-pkg.sh`). Do NOT run
the `.fish` file with bash — fish syntax (`for ... end`, `printf`
with line continuations) is not bash.

Re-running either script overwrites the same desktop file, so it is
idempotent. Restart Dolphin (or log out and back in) if the menu
entry does not appear immediately.

## set-fastfetch-logo.fish

Point fastfetch's logo at an image without losing the image later.

### Root cause

Pointing `logo.source` straight at `~/Downloads` or `/tmp` works
until the next cleanup / reboot, and then fastfetch loses its logo.
An image kept inside a git checkout is no safer: another checkout,
`git clean`, or a new machine drops it just as easily.

### What it does

1. Copies the image you give it to one fixed, rarely-cleaned place:
   `~/.local/share/fastfetch/<original filename>`
   (XDG data dir — survives config edits, cache cleanups, and
   wallpaper changes)
2. Sets `"logo": { "source": ... }` in
   `~/.config/fastfetch/config.jsonc` to that copied file, editing
   only the `source` value and keeping the rest of the file —
   comments and formatting included (the edit is done with python3,
   which is only used as a JSONC-aware text editor here)

Safety:

- The old destination image and the old config are both backed up
  as `.bak.<timestamp>` before being overwritten
- Re-running with the same image is a no-op (no extra backups)
- `--dry-run` prints what would happen and touches nothing
- After editing, the config is re-validated as JSONC; on failure the
  backup is restored and the script exits with an error
- `--restore` puts the config back from its newest backup
- It never creates a fresh `config.jsonc` from scratch: a file with
  only a logo would silently replace fastfetch's default modules.
  If there is no config yet, run `fastfetch --gen-config` first
- It deliberately does not touch `logo.type` — if the image does not
  show, check whether the terminal supports kitty/sixel first

### Usage (fish)

```fish
fish system/set-fastfetch-logo.fish ~/Downloads/duyako-avatar-4-flat-transparent.png
fish system/set-fastfetch-logo.fish ~/Pictures/logo.png --name duyako.png
fish system/set-fastfetch-logo.fish ~/Pictures/logo.png --dry-run
fish system/set-fastfetch-logo.fish --restore
```

Then run `fastfetch` to check the logo shows up.

### Verified

- 2026-11-10 (VM, simulated `config.jsonc` only — not yet run on a
  real Nyarch machine): existing `source` replaced, `logo` without
  `source` gained one, config without `logo` gained a `logo` block,
  re-run is a no-op, `--dry-run` writes nothing, overwriting a
  different destination image backs it up, `--restore` restores the
  config, missing config / non-image file / `logo` as a string all
  exit with an error instead of mangling the config.

## setup-cloudflare-warp.fish

Cloudflare WARP client (team 1b1a6) + Amsterdam exit via Box 2 (Nodaroo,
Amsterdam). WARP enrolls the machine into the Zero Trust team so it can
reach the box's private subnet (172.18.0.0/16) straight through tunnel
`box2` — no `cloudflared access tcp` per service anymore.

### What it does

1. Installs `cloudflare-warp` from the AUR (yay, falling back to paru)
   if `warp-cli` is missing
2. Enables `warp-svc` (`systemctl enable --now`)
3. Tells NetworkManager to leave the `CloudflareWARP` interface alone
   (`/etc/NetworkManager/conf.d/cloudflare-warp.conf` with
   `unmanaged-devices`, then reload + `nmcli device set ... managed no`).
   Without this, NetworkManager strips the 172.18.0.0/16 route that
   warp-svc installs — seen 2026-12-05 00:46: routes flapping in the
   log, `ip route` empty, ping 100% loss even though WARP's fwmark
   rule existed
4. Registers the device to team `1b1a6` (`warp-cli registration new`) —
   this prints an authorization link; open it in a browser, authorize,
   then press Enter to continue (a failed registration is tolerated:
   the machine may already be registered, and the final test tells
   the truth)
5. Connects WARP (`warp-cli connect`) and verifies the Amsterdam exit:
   `curl --socks5-hostname 172.18.3.1:1080 https://api.ipify.org`
   must return 185.244.1.66

### Usage

```fish
fish system/setup-cloudflare-warp.fish
fish system/setup-cloudflare-warp.fish --dry-run
fish system/setup-cloudflare-warp.fish --check
fish system/setup-cloudflare-warp.fish --team 1b1a6
fish system/setup-cloudflare-warp.fish --proxy-user dh6k:<mat-khau-proxy>
```

### Notes

- Plain WARP (without the box) exits at a Cloudflare edge near VN,
  not Amsterdam. The Amsterdam exit only happens through the SOCKS5
  proxy on the box (172.18.3.1:1080).
- The box cannot NAT (no CAP_NET_ADMIN), so there is no 0.0.0.0/0
  route through it. Per-app SOCKS5 is the exit mechanism; WARP just
  makes the box's private IPs reachable.
- The private network route 172.18.0.0/16 over tunnel `box2` was added
  with `cloudflared tunnel route ip add` on the box (the tunnel is
  locally managed, so the dashboard cannot add routes for it).
- To route only box traffic through WARP, set Split Tunnels in the
  Zero Trust dashboard (Settings -> WARP Client -> Device settings ->
  Split Tunnels -> Include, 172.18.0.0/16 only).

### Verified

- 2026-12-05, chạy thật trên Nyarch: cài + enroll team 1b1a6 + nối
  WARP đều OK, nhưng route 172.18.0.0/16 không về tới máy (không có
  trong bảng route nào, ping 172.18.3.1 mất 100% dù rule fwmark 65743
  của WARP có tồn tại), nên test cuối FAIL. Nghi nhất [suy luận]:
  NetworkManager quản lý interface CloudflareWARP nên tự gỡ route
  warp-svc cài vào — script đã thêm bước ghi conf unmanaged-devices
  (2026-12-05 00:51), chờ chạy lại để kiểm chứng. Phía box đã verify
  tốt (route tồn tại, tunnel khỏe, SOCKS5 qua IP LAN ra 185.244.1.66).
  Lối ra chắc chắn: `cloudflared access tcp --hostname proxy.dh6k.vip
  --listener 127.0.0.1:1080` + SOCKS5 127.0.0.1:1080, không cần WARP.

## nyarch-cleanup.fish

Deep system cleanup, non-interactive. v3, supersedes v2
(2026-12-09), which superseded the v1 script
(`nyarch-cleanup.fish` in `~/workspace/your_files`, 2026-10-21).
A read-only disk audit on 2026-12-14 (root 38% used, 222G free;
`/mnt/data` NTFS 96% full) exposed three v2 problems v3 fixes:
Trash was emptied regardless of age despite the ">7 days" comment
(a 1-day-old 2.89G Zalo backup was in there), orphans were
auto-removed including directly-used tools (`go`, `uv`, `boost`,
`ccache`), and browser cache cleaning missed the ~3.4G Brave/Helium
cache under `~/.cache` while pointing at a wrong Helium config path
(`~/.config/helium` instead of `~/.config/net.imput.helium`).

### What it does (v3)

1. Pacman cache: `paccache -rk1` (keep 1 instead of 2) + `-ruk0`
2. AUR helper cache + clone dir (`paru` / `yay` / plain `pacman -Sc`)
3. Journal: `--vacuum-size=100M --vacuum-time=7d`
4. Orphan packages: **listed only** by default, with a hint to mark
   directly-used tools explicit (`pacman -D --asexplicit`). Removed
   only with the explicit `--remove-orphans` flag
5. Flatpak unused
6. Regenerable caches: `~/.cache` deep clean (thumbnails, fontconfig,
   mesa shader cache, icon cache, paru/yay, pip, go-build, pnpm,
   Bazaar, tracker3, lollypop), Gradle `~/.gradle/caches` (skipped
   while GradleDaemon runs), Arduino `~/.arduino15/staging`,
   Discord/Discord PTB `Cache` (skipped while Discord runs; Serein
   untouched), `uv cache clean`, `pnpm store prune` (unreferenced
   packages only), npm cache, cargo registry cache,
   `go clean -cache`, `pip cache purge`
7. Browser cache (Brave Beta / Helium / Chromium): the big
   `~/.cache/BraveSoftware` and `~/.cache/net.imput.helium` dirs plus
   per-profile `Cache` / `Code Cache` / `GPUCache` under the real
   config paths. Skipped entirely while any browser is running.
   Cookies, logins, Local Storage and History are never touched
8. Trash: only items whose `.trashinfo` `DeletionDate` is older than
   7 days (file mtime is not trusted — an old file trashed yesterday
   stays). Items with no readable deletion date are kept.
   `/tmp` + `/var/tmp`: files older than 7 days
9. Rotated logs older than 30 days + coredumps
10. `docker` / `podman system prune -f` — no `-a`, no `--volumes`
11. `.pacnew` / `.pacsave`: listed only, never auto-deleted

It refuses to run as root (run as your normal user, it sudos the
system parts itself) and prints disk usage before/after.

### Usage (fish)

```fish
fish system/nyarch-cleanup.fish --dry-run         # xem truoc se don cai gi, khong xoa that
fish system/nyarch-cleanup.fish                   # chay that, orphan chi liet ke
fish system/nyarch-cleanup.fish --remove-orphans  # go luon orphan package
```

### Verified

- 2026-12-14 (VM, fish 3.7.0, v3): `fish -n` syntax OK; `--help`
  exits 0; `--dry-run` against a fake HOME with Trash fixtures
  (30-day-old item, 1-day-old `backup_zalo.zip`, item with no
  `DeletionDate`) targeted only the 30-day-old item, kept the other
  two, hit the new Gradle/Arduino/Discord and
  `~/.cache/BraveSoftware` + `~/.cache/net.imput.helium` paths, and
  deleted nothing. The extracted `clean_trash` function was also run
  for real against the same fake HOME: only the old item and its
  `.trashinfo` were removed. Not yet run on a real Nyarch machine —
  run `--dry-run` first there.
- 2026-12-09 (VM, fish 3.7.0, v2): `fish -n` syntax OK; `--help`
  exits 0; `--dry-run` against a fake HOME prints every step and
  deletes nothing. One live bug caught by the dry-run: `DRY_RUN` was
  first `set -l`, which fish functions cannot see, so `rm_dir`
  deleted in dry-run — fixed by making it `set -g`.

## fix-zalo-aur.fish

Fix `zalo-for-linux-bin` failing to build with a 404 from GitHub.

### Root cause

Upstream (`VN-Linux-Family/zalo-for-linux`) replaces the release asset
under the same tag without a new release: the commit hash embedded in
the AppImage filename changes (e.g. `3c3b891` -> `d4452e1`), so the
`_commithash` pinned in the AUR PKGBUILD points at a URL that no
longer exists. This has happened repeatedly (first reported 2026-07-26
for 26.7.10, again 2026-11-09 for 26.11.10).

### What it does

1. Clones / updates the AUR repo into `~/build/zalo-for-linux-bin`
   (or `--dir <path>`)
2. Reads `pkgver` from the PKGBUILD and asks the GitHub API for that
   tag's current `ZaDark` x86_64 asset name — no hardcoded hash
3. Parses the new commit hash from the filename, updates
   `_commithash` in the PKGBUILD, and runs `updpkgsums` to regenerate
   the sha256 (downloads the ~155 MB AppImage)
4. Builds and installs with `makepkg -si` (skipped with `--no-build`)

Re-running it fixes the next replacement too, for as long as upstream
keeps replacing assets under the same tag.

### Usage (fish)

```fish
fish apps/fix-zalo-aur.fish
fish apps/fix-zalo-aur.fish --no-build   # only fix the PKGBUILD, don't install
fish apps/fix-zalo-aur.fish --dir ~/build/zalo-for-linux-bin
```

Bash version, same logic, for machines without fish:
`fix-zalo-aur.sh` (`bash apps/fix-zalo-aur.sh`, same `--no-build` /
`--dir` flags). Do NOT run the `.fish` file with bash — fish syntax
(`set -l`, `switch`, `or begin`) is not bash.

### Verified

- 2026-11-09 01:54 +07: tag `26.11.10` -> hash `3680a0e`,
  sha256 x86_64 `1c5d02c22c83ea6d9684857da8683bc4154de911f1337e5ac0d06c874a4f23b9`
- 2026-11-09 01:47 +07: same tag was `d4452e1`,
  sha256 `35c6e37adfdb96546cd0e003d644950945e1d880425c13cb09f8f23e42244d30`
  — superseded within ~7 minutes. That is why the scripts fetch the
  hash live instead of hardcoding it; any hash/sha256 written here
  is a snapshot only.
- The fix is local only: the AUR PKGBUILD still needs its maintainer
  to bump `_commithash` + `pkgrel`, or upstream to stop replacing
  assets under the same tag. Flag the AUR package out-of-date if it
  404s again.

## install-ayugram-obs.fish

Install AyuGram Desktop from maintainer ZhangHua's OBS repo — the fix
when the AUR `-bin` package breaks after a system library bump.

### Root cause

`ayugram-desktop-bin` 7.0.9-5 is a prebuilt binary linked against
`libjxl.so.0.12`. Arch bumped `libjxl` to 0.13.0-1 on 2026-11-20, so
only `libjxl.so.0.13` exists and the binary dies at load time:

```
AyuGram: error while loading shared libraries: libjxl.so.0.12:
cannot open shared object file: No such file or directory
```

Plasma only shows the generic
"Launching AyuGram Desktop (Failed) / Could not activate remote peer
'com.ayugram.desktop': unit failed" — the account and messages are
fine, the binary just cannot load. Do NOT fix it with a symlink
(`libjxl.so.0.12 -> libjxl.so.0.13`): a SONAME bump can hide an ABI
change, and the next rebuild would silently break again.

### What it does

1. Refuses to run unless the machine is Nyarch / Arch-based
   (`/etc/arch-release` or `ID_LIKE` containing `arch`) — no apt,
   no dnf, this script is pacman-only
2. Adds repo `[home_ZhangHua_Arch]` to `/etc/pacman.conf`
   (idempotent, timestamped backup first; appended at the END of the
   file so official repos still win for packages the OBS repo also
   carries, e.g. chromium)
3. Downloads the OBS key to a file and runs
   `pacman-key --add` + `--lsign-key` — the key is deliberately NOT
   stored in a fish variable: fish splits command output into lines,
   so a key held in a variable loses its newlines and gpg rejects it
   with "no valid OpenPGP data found" (hit live 2026-11-20)
4. Removes the conflicting `ayugram-desktop-bin` if present
5. Installs `sudo pacman -Sy home_ZhangHua_Arch/ayugram-desktop`
   (7.2.9-3, 59 MiB, built 2026-11-20 against current system libs —
   newer than the broken `-bin` 7.0.9-5)
6. Verifies with `pacman -Q` and `ldd /usr/bin/AyuGram | grep libjxl`
   (fails if any library is still "not found")

Chaotic-AUR does not help here: it only carries
`ayugram-desktop-git`, not this stable build. Building the AUR
`ayugram-desktop` from source also works (it links against libjxl
0.13), but it is a heavy Telegram-Desktop-fork build — the OBS
prebuilt is the fast path.

### Usage (fish)

```fish
fish apps/install-ayugram-obs.fish
fish apps/install-ayugram-obs.fish --dry-run   # print what it would do, change nothing
fish apps/install-ayugram-obs.fish --check     # report repo / package / libjxl state, change nothing
fish apps/install-ayugram-obs.fish --uninstall # remove the package + the repo section
fish apps/install-ayugram-obs.fish --pacman-conf /tmp/pacman.conf  # test against another pacman.conf
```

If pacman reports a locked database (`/var/lib/pacman/db.lck`), the
script stops and does NOT delete the lock itself: check
`ps aux | grep '[p]acman'` first, and only remove the lock by hand
when no pacman/yay/paru process is actually running.

### Verified

- 2026-11-20: OBS repo listing confirms
  `ayugram-desktop-7.2.9-3-x86_64.pkg.tar.zst` (59 MiB,
  20-Nov-2026 11:19) at
  `download.opensuse.org/repositories/home:/ZhangHua/Arch/x86_64/`
- 2026-11-20 (VM, fish 4.9.3 static binary + stubbed `pacman` /
  `pacman-key`): `--help` exits 0, unknown option exits 1,
  `--check` on a non-Arch machine exits 1 with the Arch-only
  message; `--check` / `--dry-run` / `--uninstall --dry-run`
  with a fake `pacman.conf` all exit 0 and print the right steps
  (repo-present path skips re-adding; the `sed` range for
  uninstall removes exactly the repo section, leaving `[core]` /
  `[extra]` intact); the real OBS key downloads and its
  fingerprint extracts cleanly (`45401AE6E25A4E2E416F2F124E10FBA7F75604AA`).
  One live bug was caught by the stub run: `repo_present` first
  read `$pacman_conf` directly, but a fish function cannot see a
  `set -l` variable from outside, so `grep` got no file, read
  stdin and hung — fixed by passing the path as `$argv[1]`.
  Not yet run on a real Nyarch machine — run `--dry-run` first
  there, then the real install.

## vsrustium-bin (PKGBUILD) and install-vsrustium.fish

VSRustium / RSCode — VS Code rebuilt in Rust
([rokartur/rscode](https://github.com/rokartur/rscode)) — installed
as a normal pacman package instead of a tarball in `/opt` or `~/apps`.

Why a local PKGBUILD: `sudo pacman -S rscode` finds nothing (not in
the official repos), and there is no AUR package for `rscode` /
`vsrustium` either (checked 2026-12-12). Upstream only ships a Linux
`.tar.gz` / AppImage, and the Linux build has no self-update. The
PKGBUILD wraps the official release tarball, so pacman tracks the
result: `pacman -Q vsrustium-bin`, `pacman -Ql vsrustium-bin`,
`pacman -R vsrustium-bin`.

What it installs (VSRustium 1.148.0.4, 2026-12-10 — repo name
`rscode`, release name `VSRustium`, binary `vsrustium`):

- `/usr/lib/vsrustium/` — the whole extracted tree (binary,
  `bin/vsrustium` CLI wrapper, `bun`, `resources/app/`)
- `/usr/bin/vsrustium` and `/usr/bin/rscode` — symlinks to
  `bin/vsrustium` (the wrapper resolves the binary relative to
  itself, so the symlinks work)
- `/usr/share/applications/com.rokartur.vsrustium.desktop`
  (`Exec=vsrustium %F`, `Icon=vsrustium`) +
  `/usr/share/pixmaps/vsrustium.png`
- Depends: `glibc`, `gtk3`, `webkit2gtk-4.1`, `openssl` (per upstream
  README: glibc 2.39+, WebKitGTK 4.1, GTK 3, OpenSSL 3)

User data lives in `~/.vsrustium`, not in `/usr/lib` — replacing or
removing the package does not wipe settings / extensions.

### Usage (fish)

```fish
fish apps/install-vsrustium.fish --dry-run   # xem trước, không đổi gì
fish apps/install-vsrustium.fish             # build + cài (makepkg -si)
fish apps/install-vsrustium.fish --check     # gói / binary đã có chưa
fish apps/install-vsrustium.fish --uninstall # sudo pacman -R vsrustium-bin
```

Or by hand, same result:

```fish
cd apps/vsrustium-bin && makepkg -si
```

If a manual install already exists (`/opt/vsrustium`, a
`/usr/bin/vsrustium` symlink, or a hand-copied `.desktop` / icon
pacman does not own), remove it first — pacman refuses to overwrite
files it does not own:

```fish
sudo rm -rf /opt/vsrustium
sudo rm -f /usr/bin/vsrustium /usr/bin/rscode
sudo rm -f /usr/share/applications/com.rokartur.vsrustium.desktop
sudo rm -f /usr/share/icons/hicolor/512x512/apps/vsrustium.png /usr/share/pixmaps/vsrustium.png
```

### Update

`pacman -Syu` will NOT update this package — it is a local PKGBUILD,
not a repo/AUR package. To update: bump `pkgver` + `sha256sums` in
`apps/vsrustium-bin/PKGBUILD` to the new release (tag `v<version>`,
asset `VSRustium-<version>-linux-x64.tar.gz`, sha256 from the release
notes), update `.SRCINFO` to match, then rebuild:

```fish
cd apps/vsrustium-bin && makepkg -si
```

### Verified

- 2026-12-12 (VM): tarball downloaded, sha256
  `1feb1d7054ec7625d5b0de4ef2aef34a6e135136a199998c742379bd2fea0367`
  matches the release notes; contents listed — top dir
  `VSRustium-linux-x64/` with `vsrustium`, `bun`, `bin/vsrustium`,
  `vsrustium.png`, `com.rokartur.vsrustium.desktop`,
  `resources/app/product.json` (`applicationName: vsrustium`,
  `dataFolderName: .vsrustium`); `PKGBUILD` passes `bash -n`.
  Not yet built on a real Nyarch machine — `makepkg` / `pacman`
  do not exist on this VM, so run `--dry-run` first there, then
  the real install.

## install-equicord-phoenix.fish

Equicord-2 (`Equicord/Equicord-2`) for Discord Phoenix, the devbuild
way: download the prebuilt `libequicord.so` from upstream's `devbuild`
release and create a launcher. No Rust/Node/pnpm/just toolchain, no
building from source.

What this actually is, plainly:

- Equicord-2 is not a standalone app and not the old Electron
  Equicord. It is a loader injected into Discord Phoenix (Discord's
  native Rust desktop client) via `LD_PRELOAD`. Without Phoenix, the
  `.so` does nothing.
- Upstream says it is not production ready and there are no stable
  releases. The `devbuild` release is rebuilt by CI from `main` on
  every push and its tag is force-moved, so there is no version to
  pin: updating means re-running this script.
- On Linux, plugins / gateway events / settings pages work; message
  hooks, REST, toasts, the typing hook and devtools are not ported
  yet.
- Client mods violate Discord's Terms of Service (upstream states
  this in its README). Account risk is on whoever runs this.
- A Phoenix update can break the loader's locators at any time. The
  stock Discord launcher is left untouched as the fallback: plain
  `discord` runs without Equicord.
- Do not preload Sunbird into the same Phoenix alongside Equicord
  [Inference: two loaders hooking one process will step on each
  other].
- Main route since 2026-12-24: the `discord` package (Stable) with
  Phoenix switched on in Settings > Phoenix. That package is only a
  bootstrapper; the real Phoenix binary lives in
  `~/.config/discord/phoenix-<version>/bin/discord-phoenix` and
  self-updates into a new version folder. The launcher therefore runs
  `discord` with `LD_PRELOAD` instead of pinning a versioned path, and
  the loader only attaches when the exe is named `discord-phoenix`, so
  it stays inert in the launcher process. [Unverified: whether the
  `discord` launcher strips `LD_PRELOAD` when spawning Phoenix has not
  been checked on a real Nyarch machine yet — read
  `~/.local/share/equicord/equicord.log` after the first launch.]
- The AUR `discord-phoenix` package is no longer the main route and
  the script no longer installs it. An already-installed standalone
  `discord-phoenix` binary is still used as a fallback, and
  `--phoenix-bin` forces a specific binary.

### What it does

1. Detects Phoenix in order: `--phoenix-bin`, then the `discord`
   package (a `discord` command plus
   `~/.config/discord/phoenix-*/bin/discord-phoenix`, newest version
   reported, `launcher_settings.toml` distribution checked), then an
   already-installed standalone `discord-phoenix` binary (PATH,
   `/opt/discord-phoenix/...`). If Phoenix is missing it stops and
   prints how to switch it on in Settings; it installs nothing.
   `--skip-phoenix` skips detection and points the launcher at
   `discord`.
2. Downloads `libequicord.so` from the `devbuild` release to a temp
   file, checks it is an ELF of plausible size, then replaces
   `~/.local/share/equicord/libequicord.so` (previous copy kept as
   `libequicord.so.bak`). A failed download leaves the old lib intact.
3. Writes launchers `~/.local/bin/discord-phoenix-equicord` and
   `~/.local/share/applications/discord-phoenix-equicord.desktop`,
   both running `env LD_PRELOAD=<lib> <discord|phoenix>`.
4. Records URL, sha256, download date, mode, launch command and the
   detected Phoenix path in
   `~/.local/share/equicord/devbuild-info.txt`. Loader log:
   `~/.local/share/equicord/equicord.log`.

### Usage (fish)

```fish
fish apps/install-equicord-phoenix.fish --dry-run   # preview, changes nothing
fish apps/install-equicord-phoenix.fish             # install / update
fish apps/install-equicord-phoenix.fish --check     # report state, changes nothing
fish apps/install-equicord-phoenix.fish --launch    # install, then open Phoenix
fish apps/install-equicord-phoenix.fish --uninstall # remove lib + launchers only
fish apps/install-equicord-phoenix.fish --phoenix-bin /path/to/discord-phoenix
```

`--uninstall` keeps Equicord settings/logs in
`~/.local/share/equicord` and keeps the `discord` /
`discord-phoenix` packages.

### Update

Re-run the script. It re-downloads the current `devbuild` lib, keeps
the previous one as `libequicord.so.bak`, and rewrites the launchers.
Close Phoenix fully and reopen it through the Equicord launcher for
the new lib to load.

### Verified

- 2026-12-18: upstream README/justfile/release workflow read at
  `main` `da66399`; the `devbuild` tag points at that same commit and
  the release workflow uploads `libequicord.so` built on
  `ubuntu-latest`. AUR `discord-phoenix` PKGBUILD read the same day:
  2.0.101686-1, access gate patched, binary
  `/opt/discord-phoenix/bin/discord-phoenix` with a
  `/usr/bin/discord-phoenix` symlink, desktop icon
  `com.discord.libdiscord`.
- 2026-12-18 (VM): the `devbuild` download URL serves a real asset —
  31,281,600 bytes, ELF 64-bit x86-64 shared object, sha256
  `6da921c82cf441ff41783f4a9643776bc481deef791f6d02a3661556d9d0d78e`
  (will change on the next upstream push; that is the point of
  devbuild). Script syntax-checked with fish 4.9.3 and run against a
  fake HOME with stub Phoenix/curl: `--dry-run`, `--check`,
  `--phoenix-bin=...`, missing-Phoenix error, real install
  (lib + info + CLI/desktop launchers, wrapper passes `LD_PRELOAD`
  through), failed download keeping the old lib, and `--uninstall`
  all pass.
- 2026-12-24: upstream `docs/architecture.md` at `main` `49b9d61`
  states the Linux loader attaches only for an exe named
  `discord-phoenix` / `DiscordDevelopment` (helpers and anything else
  inheriting `LD_PRELOAD` are left alone), and that Stable/PTB/Canary
  switched to Phoenix run from a `phoenix-<version>` folder with
  updates named in `install-state/phoenix.toml`. Script reworked to
  the `discord` package route and tested on this VM (fish 3.7.0, fake
  HOME, stub `discord`/Phoenix/curl/pacman): `--check`, `--dry-run`,
  missing-Phoenix error, package-wins-over-direct,
  `distribution != "phoenix"` warning, `--phoenix-bin`, invalid
  override, `--skip-phoenix`, real install (lib + info + launchers,
  wrapper execs `discord` with `LD_PRELOAD`), reinstall keeping
  `.bak`, and `--uninstall` all pass.
- Not yet run on a real Nyarch machine, and Phoenix itself was a
  stub in the VM tests. Run `--dry-run` first there, then the real
  install, then check `~/.local/share/equicord/equicord.log` after
  the first launch — that log is also what settles whether the
  `discord` launcher passes `LD_PRELOAD` through to Phoenix.

## update-ytm-rs-nightly.fish

Aeri (formerly ytm-rs; the repo is now `grapedjuice/aeri`), managed
by pacman instead of the self-updating user install in
`~/.local/lib/ytm-rs`. The AUR `ytm-rs-nightly-bin` only moves when
its maintainer bumps it by hand (it sat at `0.4.2nightly.20261209`
while upstream was already on `0.4.3-nightly.20261216`). This script
asks the GitHub API for the 30 newest releases — stable and nightly
alike — picks the highest version among those carrying a
`.pkg.tar.zst` asset (compared with pacman's `vercmp`, not by
publish date), and installs it with `pacman -U`, but only when it is
newer than the installed package: it never downgrades. So stable
`0.5.1` beats nightly `0.5.1.nightly.20261226`, and a later nightly
beats an older stable. It is the upstream binary, so Last.fm keeps
working; the package's `pacman.txt` marker turns the app's
self-updater off. The filename keeps its old `-nightly` suffix so
existing habits and paths keep working.

The package itself is still named `ytm-rs` even in `v0.5.1`
(`pkgname=ytm-rs`, `pkgver=1:0.5.1-1`, binary `/usr/bin/ytm-rs`,
desktop entry `ytm-rs.desktop` with `Name=Aeri`, registering both
the `ytm-rs` and `aeri` URL schemes), so the script's `pacman -Q
ytm-rs` / `pgrep ytm-rs` checks stay as they are on purpose.

Settings in `~/.local/share/ytm-rs` (including the pywal
`theme.conf`) and sign-ins in the keyring are kept. The user install
must be removed first, otherwise `~/.local/bin` shadows `/usr/bin`
and the old build keeps launching; `--migrate` backs the data up and
runs upstream's `install.sh --uninstall` (which also removes the
autostart entry — re-enable it in Settings afterwards).

### Usage (fish)

```fish
sudo pacman -S jq   # one-time dependency
fish apps/update-ytm-rs-nightly.fish --dry-run --migrate  # preview
fish apps/update-ytm-rs-nightly.fish --migrate            # first switch
fish apps/update-ytm-rs-nightly.fish                      # newest stable/nightly
```

To have it ride along with Nyarch Updater instead of running it by
hand, install the gnome-terminal shim with `--with-aeri` (see
[install-gnome-terminal-shim.sh](#install-gnome-terminal-shimsh)):
the script then runs after the Arch, AUR and Flatpak update buttons
alike. Close Aeri before updating, or the script reports it running
and skips.

### Verified

- 2026-12-19: AUR `ytm-rs-nightly-bin` checked at
  `0.4.2nightly.20261209-1` (last updated 2026-12-09) against
  upstream nightly `v0.4.3-nightly.20261216`; upstream `linux/arch.sh`
  and `linux/install.sh` read for the package layout, the
  `pacman.txt` marker, and uninstall keeping settings/keyring.
  The jq asset filter was tested on synthetic release JSON in the VM.
- 2026-12-19 (Nyarch, real run): `--migrate` switched the user
  install to the pacman package, `ytm-rs 1:0.4.3nightly.20261218-1`
  at `/usr/bin/ytm-rs`. Same day the script learned to stop when
  already on the newest nightly, download to a `.part` file, and
  verify the asset's sha256 against the GitHub API digest (the
  20261218 asset carries one); that patch's download path only runs
  when a newer nightly exists, and fish syntax was not checked in
  the VM (no fish there).
- 2026-12-21: upstream shipped stable Aeri `v0.5.0` while the newest
  nightly was `v0.4.3-nightly.20261220`, which a nightly-only script
  would have missed. The script now considers stable and nightly
  releases together, picks the highest version via `vercmp`, prefers
  the `aeri-*` asset over its identical `ytm-rs-*` copy, and refuses
  to downgrade. The jq candidate filter was tested in the VM on
  synthetic release JSON (stable/nightly mix, draft and pkg-less
  releases excluded, duplicate `aeri-*`/`ytm-rs-*` assets). The first
  Nyarch `--dry-run` the same day caught a real bug the VM test could
  not: a `string replace` regex starting with `-` is parsed as an
  option unless `--` precedes it, which emptied every candidate
  version and made the script pick the oldest release in the list.
  Fixed by adding `--` (also in the older installed-version parsing,
  which had the same latent bug) and by aborting when a version
  cannot be parsed instead of comparing empty strings.
- 2026-12-27: upstream renamed the repo `grapedjuice/ytm-rs` ->
  `grapedjuice/aeri` and shipped stable `v0.5.1` there (the old API
  URL only still worked via GitHub's rename redirect). The script
  now queries `grapedjuice/aeri`. The `v0.5.1` package was downloaded
  and inspected in the VM: sha256 matches the API digest,
  `.PKGINFO` still says `pkgname=ytm-rs` / `pkgver=1:0.5.1-1`, and
  the desktop entry registers both `ytm-rs` and `aeri` schemes.
  This also exposed a version-ordering trap: since the rename,
  nightly asset filenames carry a dot before `nightly`
  (`aeri-0.5.1.nightly.20261226-1-...`) while the pkgver inside
  does not (`1:0.5.1nightly.20261226-1`, checked in that package's
  `.PKGINFO` too). The script derives candidate versions from asset
  filenames, and `vercmp` ranks a dotted alpha segment above the
  bare version (`1.0a < 1.0 < 1.0.a`, man `vercmp`), so the
  unpatched script picked that nightly over stable `0.5.1` — and
  would have "upgraded" a stable install back down to it. Versions
  are now normalised (`.nightly.` -> `nightly.`, matching the real
  pkgver) on both the candidate and installed sides before
  comparing. Verified in the VM against the live GitHub API with
  fish syntax checked and `vercmp`/`pacman` stubbed (the stub
  implements the man-page ordering): installed
  `1:0.4.3nightly.20261219-1`, `1:0.5.1nightly.20261226-1`, and no
  package all select `v0.5.1` stable / `aeri-0.5.1-1-x86_64.pkg.tar.zst`;
  installed `1:0.5.1-1` reports already newest. Same day on the real
  Nyarch machine, `--dry-run` with `ytm-rs 1:0.5.1nightly.20261226-1`
  installed correctly selected `v0.5.1` stable, and the user then
  ran the real install the same evening and reported it done.

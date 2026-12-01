#!/usr/bin/env python3
"""Export Pywal colors to a static Firefox theme (.xpi).

Reads ~/.cache/wal/colors.json (pywal16 format, also what KDE Material You
Colors writes with "Apply to Pywal") and builds a static theme using the
same palette -> browser-color mapping as Pywalfox's default dark/light
templates, so the result looks like the Pywalfox theme -- but Firefox
loads it natively at startup, with no extension / daemon / Python spawn
in the path. That is the whole point: instant, no flash of the default
theme waiting for a fetch.

Usage:
  ./pywal/export-pywal-firefox-theme.py
  ./pywal/export-pywal-firefox-theme.py --light -o ~/pywal-theme-light.xpi
  ./pywal/export-pywal-firefox-theme.py --colors ~/.cache/wal/colors.json --name "Pywal Dark"

Install (Firefox Developer Edition / Nightly / ESR only, unsigned):
  1. about:config -> xpinstall.signatures.required = false
  2. about:addons -> gear icon -> Install Add-on From File -> pick the .xpi
     (or drag the .xpi into a Firefox window)
  3. Disable Pywalfox while this theme is active, or it will overwrite
     the static theme on its next fetch / `pywalfox update`.

Regenerate on every wallpaper change: the .xpi is a snapshot, it does
not follow colors.json. The version auto-bumps from the current time so
Firefox accepts reinstalling over the previous build.
"""

import argparse
import json
import os
import sys
import time
import zipfile
from pathlib import Path


def normalize_hex(value):
    """'#110020', '#110020ff' (alpha suffix) and '110020' -> '#110020'."""
    h = str(value).strip().lstrip("#")
    h = "".join(c for c in h if c in "0123456789abcdefABCDEF")[:6]
    if len(h) == 3:  # short form, e.g. 'abc' -> 'aabbcc'
        h = "".join(c * 2 for c in h)
    if len(h) != 6:
        raise ValueError(f"not a hex color: {value!r}")
    return "#" + h.lower()


def change_luminance(hex_color, lum, min_v=0, max_v=255):
    """Port of Pywalfox's changeLuminance() (src/utils/colors.ts)."""
    h = normalize_hex(hex_color).lstrip("#")
    if h == "000000" and lum > 0:
        h = "0d0d0d"
    out = "#"
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16)
        c = round(min(max(min_v, c + c * lum), max_v))
        out += f"{c:02x}"
    return out


def load_pywal_colors(path):
    data = json.loads(Path(path).expanduser().read_text())
    raw = data.get("colors", data)
    if isinstance(raw, list):
        vals = raw
    elif isinstance(raw, dict):
        vals = [raw[f"color{i}"] for i in range(16)]
    else:
        raise ValueError(f"unrecognised colors.json format in {path}")
    if len(vals) < 16:
        raise ValueError(f"need 16 colors, got {len(vals)} in {path}")
    return [normalize_hex(v) for v in vals[:16]]


def build_palette(colors, mode):
    c = colors
    ext16 = change_luminance(c[0], 1.25)          # backgroundLight (dark)
    ext18 = change_luminance(c[0], 1.85)          # backgroundExtra (dark)
    ext19 = change_luminance(c[7], 0.1, 205, 220)  # background (light)
    if mode == "dark":
        return {
            "background": c[0], "backgroundLight": ext16,
            "backgroundExtra": ext18, "accentPrimary": c[10],
            "accentSecondary": c[13], "text": c[15], "textFocus": "#ffffff",
        }
    return {
        "background": ext19, "backgroundLight": "#ffffff",
        "backgroundExtra": c[7], "accentPrimary": c[3],
        "accentSecondary": c[5], "text": ext16, "textFocus": c[0],
    }


BASE_TEMPLATE = {
    "icons": "accentPrimary", "icons_attention": "accentSecondary",
    "frame": "background", "frame_inactive": "background",
    "tab_text": "textFocus", "tab_loading": "accentPrimary",
    "tab_background_text": "text", "tab_selected": "backgroundLight",
    "tab_line": "backgroundLight", "toolbar": "backgroundLight",
    "toolbar_text": "textFocus", "toolbar_field_text": "text",
    "toolbar_field_text_focus": "textFocus",
    "toolbar_field_border_focus": "backgroundLight",
    "toolbar_field_highlight": "accentPrimary",
    "toolbar_top_separator": "background",
    "toolbar_vertical_separator": "backgroundLight",
    "ntp_background": "background", "ntp_text": "text",
    "ntp_card_background": "backgroundLight",
    "popup": "backgroundLight", "popup_border": "backgroundLight",
    "popup_text": "text", "popup_highlight": "accentPrimary",
    "popup_highlight_text": "background", "sidebar": "backgroundLight",
    "sidebar_text": "text", "sidebar_highlight": "accentPrimary",
    "sidebar_highlight_text": "textFocus",
    "button_background_hover": "backgroundExtra",
    "button_background_active": "backgroundExtra",
}

DARK_EXTRA = {
    "tab_background_separator": "backgroundLight",
    "toolbar_field": "backgroundExtra",
    "toolbar_field_focus": "backgroundExtra",
    "toolbar_field_border": "backgroundLight",
    "toolbar_field_separator": "backgroundLight",
    "toolbar_field_highlight_text": "background",
    "toolbar_bottom_separator": "backgroundLight",
    "sidebar_border": "backgroundLight",
}

LIGHT_EXTRA = {
    "tab_background_separator": "background",
    "toolbar_field": "backgroundLight",
    "toolbar_field_focus": "backgroundLight",
    "toolbar_field_border": "background",
    "toolbar_field_separator": "background",
    "toolbar_field_highlight_text": "backgroundLight",
    "toolbar_bottom_separator": "background",
    "sidebar_border": "background",
}


def build_browser_theme(palette, mode):
    template = dict(BASE_TEMPLATE)
    template.update(DARK_EXTRA if mode == "dark" else LIGHT_EXTRA)
    return {key: palette[pal_key] for key, pal_key in template.items()}


def build_manifest(colors, mode, name, theme_id, version):
    palette = build_palette(colors, mode)
    # "theme" applies under a light OS scheme, "dark_theme" under a dark
    # one; duplicating the same colors into both makes the theme stay
    # exactly the chosen mode regardless of the OS scheme (if dark_theme
    # were omitted Firefox would fall back to "theme", but explicit is
    # safer, and it is what the Nova examples do).
    theme_obj = {
        "colors": build_browser_theme(palette, mode),
        "properties": {
            "color_scheme": mode,
            "content_color_scheme": mode,
        },
    }
    return {
        "manifest_version": 2,
        "name": name,
        "version": version,
        "description": (
            f"Static Firefox theme generated from Pywal colors ({mode}). "
            "Regenerate on wallpaper change; it does not follow colors.json."
        ),
        "browser_specific_settings": {"gecko": {"id": theme_id}},
        "theme": theme_obj,
        "dark_theme": theme_obj,
    }


def default_colors_path():
    cache = os.environ.get("XDG_CACHE_HOME") or os.path.join(
        os.path.expanduser("~"), ".cache")
    return os.path.join(cache, "wal", "colors.json")


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--colors", default=default_colors_path(),
                    help="pywal colors.json (default: %(default)s)")
    ap.add_argument("-o", "--output", default="pywal-theme.xpi",
                    help="output .xpi path (default: %(default)s)")
    ap.add_argument("--mode", choices=["dark", "light"], default="dark")
    ap.add_argument("--light", action="store_true",
                    help="shorthand for --mode light")
    ap.add_argument("--name", default="Pywal Theme")
    ap.add_argument("--id", default="pywal-theme@dh6k.local",
                    help="theme ID (keep stable across regenerations)")
    ap.add_argument("--version", default=None,
                    help="manifest version; default auto-bumps from time")
    ap.add_argument("--manifest-only", action="store_true",
                    help="write manifest.json next to the output instead of an .xpi "
                         "(for about:debugging Load Temporary Add-on testing)")
    ap.add_argument("--dry-run", action="store_true",
                    help="print manifest.json and write nothing")
    args = ap.parse_args()
    mode = "light" if args.light else args.mode
    version = args.version or time.strftime("1.0.%Y%m%d.%H%M%S")

    try:
        colors = load_pywal_colors(args.colors)
    except (OSError, ValueError, KeyError, json.JSONDecodeError) as e:
        print(f"error: cannot read {args.colors}: {e}", file=sys.stderr)
        return 1

    manifest = build_manifest(colors, mode, args.name, args.id, version)
    text = json.dumps(manifest, indent=2) + "\n"
    if args.dry_run:
        print(text, end="")
        return 0

    out = Path(args.output).expanduser()
    if args.manifest_only:
        out = out.with_suffix("") if out.suffix == ".xpi" else out
        out = Path(str(out) + "-manifest.json") if out.suffix else out / "manifest.json"
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(text)
    else:
        out.parent.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as zf:
            zf.writestr("manifest.json", text)
    print(f"wrote {out}  ({mode}, v{version}, "
          f"background={manifest['theme']['colors']['frame']})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

#!/usr/bin/env python3
"""Pywal -> ytm-rs theme.conf.

ytm-rs (grapedjuice/ytm-rs, native YouTube Music desktop app) reads a
`theme.conf` in its data folder -- `~/.local/share/ytm-rs/theme.conf`
on Linux -- and follows it within a couple of seconds, no restart.
Format, from upstream `src/theme.rs` (main, `FileTheme::parse`):

    # a line starting with # is a comment
    accent = #e0af68
    background = #1a1b26
    text = #c0caf5
    text-dim = #a9b1d6
    text-faint = #565f89
    surface = #1f2335
    menu = #24283b

One `name = #rrggbb` per line (`:` works too, quotes are stripped).
Aliases the parser accepts: `bg` for background, `foreground`/`fg`
for text, `aux-foreground`/`secondary` for text-dim, `faint` for
text-faint. Unknown names are ignored. Any slot may be left out:
with a background, pages are that flat colour instead of the album
art, and what isn't given is mixed from the background and the text.

This script reads `~/.cache/wal/colors.json` as written by KDE
Material You Colors (`pywal=True`); do NOT run `wal -i` by hand, it
would generate a different (pywal16) palette and be overwritten
anyway. Mapping:

    background = special.background
    text       = special.foreground
    accent     = colors.color4            (same accent as the
                                           Antigravity native script;
                                           --accent / --accent-color
                                           to override)
    surface    = background -> text, 6%   (same ratios as upstream
    menu       = background -> text, 11%   FileTheme::filled())
    text-dim   = text -> background, 28%
    text-faint = text -> background, 50%

`--minimal` writes only accent/background/text and lets ytm-rs do
that mixing itself -- the result is identical, the file is shorter.

In ytm-rs, pick Settings -> Appearance -> Accent colour -> From file
once; after that every wallpaper change recolors the app live.

Hook it on wallpaper change (Material You runs the hook with
`shell=True`, so `;` chaining works -- one hook only, don't clobber
the Antigravity one):

    # ~/.config/kde-material-you-colors/config.conf, [CUSTOM] section:
    on_change_hook = python3 /home/dh6k/nyarch-utilities/pywal/sync-pywal-antigravity-native.py; python3 /home/dh6k/nyarch-utilities/pywal/sync-pywal-ytm-rs.py

Or run `install-pywal-ytm-rs-hook.fish` once -- it appends this
script to whatever hook is already there.

Usage:
    python3 pywal/sync-pywal-ytm-rs.py
    python3 pywal/sync-pywal-ytm-rs.py --dry-run
    python3 pywal/sync-pywal-ytm-rs.py --accent-color 6   # cyan accent
    python3 pywal/sync-pywal-ytm-rs.py --accent '#e095ce'
    python3 pywal/sync-pywal-ytm-rs.py --minimal
"""
import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HOME = Path.home()
WAL_JSON = HOME / ".cache" / "wal" / "colors.json"


def default_output() -> Path:
    data_home = os.environ.get("XDG_DATA_HOME") or str(HOME / ".local" / "share")
    return Path(data_home) / "ytm-rs" / "theme.conf"


def normalize_hex(value):
    """'#110020', '#110020ff' (alpha suffix) and '110020' -> '#110020'."""
    h = str(value).strip().lstrip("#")
    h = "".join(c for c in h if c in "0123456789abcdefABCDEF")[:6]
    if len(h) == 3:  # short form, e.g. 'abc' -> 'aabbcc'
        h = "".join(c * 2 for c in h)
    if len(h) != 6:
        raise ValueError(f"not a hex color: {value!r}")
    return "#" + h.lower()


def lerp(a: str, b: str, t: float) -> str:
    """Mix hex colour a toward b by t (0..1), like upstream lerp_color."""
    ah, bh = normalize_hex(a)[1:], normalize_hex(b)[1:]
    out = "#"
    for i in (0, 2, 4):
        ca, cb = int(ah[i:i + 2], 16), int(bh[i:i + 2], 16)
        out += f"{round(ca + (cb - ca) * t):02x}"
    return out


def load_pywal_colors(path: Path):
    """Return (background, foreground, [color0..color15]) from colors.json."""
    data = json.loads(path.read_text())
    raw = data.get("colors", data)
    if isinstance(raw, list):
        vals = raw
    elif isinstance(raw, dict):
        vals = [raw[f"color{i}"] for i in range(16)]
    else:
        raise ValueError(f"unrecognised colors.json format in {path}")
    if len(vals) < 16:
        raise ValueError(f"need 16 colors, got {len(vals)} in {path}")
    colors = [normalize_hex(v) for v in vals[:16]]
    special = data.get("special") or {}
    bg = normalize_hex(special["background"]) if "background" in special else colors[0]
    fg = normalize_hex(special["foreground"]) if "foreground" in special else colors[7]
    return bg, fg, colors


def build_theme(bg: str, fg: str, accent: str, minimal: bool) -> str:
    lines = [
        "# ytm-rs colours, generated from pywal -- do not edit by hand.",
        "# Regenerate with: python3 pywal/sync-pywal-ytm-rs.py",
        "# (ytm-rs follows this file within a couple of seconds, no restart.)",
        "",
        f"accent = {accent}",
        f"background = {bg}",
        f"text = {fg}",
    ]
    if not minimal:
        lines += [
            f"text-dim = {lerp(fg, bg, 0.28)}",
            f"text-faint = {lerp(fg, bg, 0.50)}",
            f"surface = {lerp(bg, fg, 0.06)}",
            f"menu = {lerp(bg, fg, 0.11)}",
        ]
    return "\n".join(lines) + "\n"


def main() -> int:
    ap = argparse.ArgumentParser(description="Sync pywal colors to ytm-rs theme.conf")
    ap.add_argument("--colors", default=str(WAL_JSON),
                    help="pywal colors.json (default: %(default)s)")
    ap.add_argument("-o", "--output", default=str(default_output()),
                    help="theme.conf to write (default: %(default)s)")
    ap.add_argument("--accent", default=None,
                    help="accent as #rrggbb (overrides --accent-color)")
    ap.add_argument("--accent-color", type=int, default=4,
                    help="pywal color index for the accent, 0-15 (default: 4)")
    ap.add_argument("--minimal", action="store_true",
                    help="write only accent/background/text; ytm-rs derives the rest")
    ap.add_argument("--dry-run", action="store_true",
                    help="print theme.conf and write nothing")
    ap.add_argument("--no-notify", action="store_true",
                    help="skip the desktop notification")
    args = ap.parse_args()

    colors_path = Path(args.colors).expanduser()
    if not colors_path.exists():
        print(f"no {colors_path} -- check kde-material-you-colors has "
              "pywal=True, then change wallpaper once", file=sys.stderr)
        return 1
    if not 0 <= args.accent_color <= 15:
        print(f"--accent-color must be 0-15, got {args.accent_color}", file=sys.stderr)
        return 1

    try:
        bg, fg, colors = load_pywal_colors(colors_path)
        accent = normalize_hex(args.accent) if args.accent else colors[args.accent_color]
    except (OSError, ValueError, KeyError, json.JSONDecodeError) as e:
        print(f"error: cannot read {colors_path}: {e}", file=sys.stderr)
        return 1

    text = build_theme(bg, fg, accent, args.minimal)
    if args.dry_run:
        print(text, end="")
        return 0

    out = Path(args.output).expanduser()
    if out.exists() and out.read_text() == text:
        print(f"unchanged {out} (accent {accent}, background {bg}, text {fg})")
        return 0
    out.parent.mkdir(parents=True, exist_ok=True)
    # Atomic write: ytm-rs re-reads this file every ~2s, never show it half-written.
    fd, tmp = tempfile.mkstemp(dir=str(out.parent), prefix=".theme.conf.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w") as f:
            f.write(text)
        os.replace(tmp, out)
    except BaseException:
        os.unlink(tmp)
        raise
    print(f"wrote {out}  (accent {accent}, background {bg}, text {fg})")
    notify = shutil.which("notify-send")
    if notify and not args.no_notify:
        subprocess.run(
            [notify, "ytm-rs pywal",
             f"Accent {accent}  Background {bg}  Text {fg}"],
            check=False,
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

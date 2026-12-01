#!/usr/bin/env python3
"""Pywal -> Antigravity desktop app, native Appearance only (no BetterGravity).

Antigravity's own Appearance page is the only official surface: custom
Background / Foreground / Accent. The running app does not reload
external edits to ~/.gemini/config/config.json, so there is no
fully-automatic native path -- this script just makes the manual
paste a 10-second job:

- reads ~/.cache/wal/colors.json (written by KDE Material You Colors,
  pywal=True; do NOT run `wal -i`)
- prints the 3 hex values to paste into Settings -> Appearance
- sends a desktop notification with the same 3 values, so the hook
  can surface them on every wallpaper change

Hook it the same way as the BetterGravity script:

    # ~/.config/kde-material-you-colors/config.conf, [CUSTOM] section:
    on_change_hook = python3 /home/dh6k/nyarch-utilities/pywal/sync-pywal-antigravity-native.py

Usage (manual test):
    python3 pywal/sync-pywal-antigravity-native.py
"""
import json
import shutil
import subprocess
import sys
from pathlib import Path

HOME = Path.home()
WAL_JSON = HOME / ".cache" / "wal" / "colors.json"


def main() -> int:
    if not WAL_JSON.exists():
        print(f"no {WAL_JSON} -- check kde-material-you-colors has pywal=True, then change wallpaper once", file=sys.stderr)
        return 1
    wal = json.loads(WAL_JSON.read_text())
    sp, c = wal["special"], wal["colors"]
    bg, fg, accent = sp["background"], sp["foreground"], c["color4"]
    print("Paste into Antigravity: Settings -> Appearance (custom colors):")
    print(f"  Background: {bg}")
    print(f"  Foreground: {fg}")
    print(f"  Accent:     {accent}  (pywal color4; cyan alt: {c['color6']})")
    notify = shutil.which("notify-send")
    if notify:
        subprocess.run(
            [notify, "Antigravity pywal",
             f"Background {bg}  Foreground {fg}  Accent {accent}"],
            check=False,
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

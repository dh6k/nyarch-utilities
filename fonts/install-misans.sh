#!/usr/bin/env bash
# Install MiSans (downloaded from hyperos.mi.com/font) on Nyarch / Arch
# and make it the first choice for every language, with Noto kept as
# fallback behind it -- NOT deleted.
#
# Why Noto stays: the official MiSans Global family is split into
# separate files (MiSans, MiSans TC, MiSans L3, MiSans Latin, ...).
# MiSans Latin alone covers no CJK, and MiSans L3 covers ONLY rare
# characters (it does not include the common L1+L2 set), so neither
# can be put first on its own. Japanese / Korean coverage of the
# downloaded file is also not guaranteed -- if a glyph is missing
# from MiSans, fontconfig falls through to Noto instead of tofu
# or AR PL New Sung.
#
# Rendering defaults (verified on the author's 15.6" Nyarch laptop):
# antialias on, hintstyle hintslight, subpixel rgba none,
# lcdfilter lcdnone (grayscale anti-aliasing, no subpixel).
# NOTE: rgba rgb + hintmedium was tried first and looked bad on
# this machine (colour fringing / uneven strokes at 11pt), and
# hintmedium + rgba none still looked bad. hintslight + rgba none
# is the combination that looks clean. Do not "improve" this back
# to rgb/medium without re-testing on the real machine.
#
# Usage:
#   1. Download the MiSans zip(s) in a browser from
#      https://hyperos.mi.com/font/en/download/ (accept the licence).
#   2. chmod +x fonts/install-misans.sh
#      ./fonts/install-misans.sh ~/Downloads/MiSans*.zip
#   You may pass several zips at once (e.g. MiSans + MiSans TC).
set -euo pipefail

if [ "$#" -eq 0 ]; then
    echo "Usage: $0 <MiSans zip> [more zips...]" >&2
    echo "Example: $0 ~/Downloads/MiSans*.zip" >&2
    exit 1
fi
command -v unzip >/dev/null 2>&1 || { echo "Missing unzip. Install it first: sudo pacman -S unzip" >&2; exit 1; }
command -v fc-cache >/dev/null 2>&1 || { echo "Missing fontconfig (fc-cache)." >&2; exit 1; }

TARGET="$HOME/.local/share/fonts/MiSans"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TARGET"

echo "== 1. Extract fonts =="
FOUND=0
for zip in "$@"; do
    [ -f "$zip" ] || { echo "Not found: $zip" >&2; exit 1; }
    echo "Unzipping: $zip"
    unzip -o -q "$zip" -d "$TMP"
done
# Copy every .ttf/.otf found at any depth in the zip(s).
while IFS= read -r -d '' f; do
    cp "$f" "$TARGET/"
    FOUND=$((FOUND + 1))
done < <(find "$TMP" -type f \( -iname '*.ttf' -o -iname '*.otf' \) -print0)
if [ "$FOUND" -eq 0 ]; then
    echo "ERROR: no .ttf/.otf found in the given zip(s)." >&2
    exit 1
fi
echo "Installed $FOUND font file(s) to: $TARGET"
ls "$TARGET"

echo
echo "== 2. Write fontconfig (MiSans VF first, Noto as fallback) =="
FONT_CONF="$HOME/.config/fontconfig/fonts.conf"
mkdir -p "$HOME/.config/fontconfig"
if [ -f "$FONT_CONF" ]; then
    BACKUP="$FONT_CONF.bak.$(date +%Y%m%d-%H%M%S)"
    cp "$FONT_CONF" "$BACKUP"
    echo "Backed up previous fonts.conf to: $BACKUP"
fi

cat > "$FONT_CONF" <<'EOF'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <!-- VF first for everything CJK. "MiSans VF" is the variable
       font for Simplified Chinese, "MiSans TC VF" for Traditional
       Chinese (the "Misans TC VF" spelling is also listed because
       some sources spell it that way; fontconfig silently ignores
       names that are not installed). Static MiSans / MiSans TC
       stay second, Noto stays as fallback after them.
       Note on Noto VF: Noto CJK variable-font packages share the
       same family names as the static ones ("Noto Sans CJK JP",
       etc.), so they cannot be forced by name alone. If the VF
       package is installed instead of the static one, that VF
       will be used automatically under the same name. -->
  <alias>
    <family>sans-serif</family>
    <prefer>
      <family>MiSans VF</family>
      <family>MiSans TC VF</family>
      <family>Misans TC VF</family>
      <family>MiSans</family>
      <family>MiSans TC</family>
      <family>Noto Sans</family>
      <family>Noto Sans CJK JP</family>
      <family>Noto Sans CJK KR</family>
      <family>Noto Sans CJK SC</family>
      <family>Noto Sans CJK TC</family>
    </prefer>
  </alias>
  <alias>
    <family>serif</family>
    <prefer>
      <family>Noto Serif</family>
      <family>Noto Serif CJK JP</family>
      <family>Noto Serif CJK KR</family>
      <family>Noto Serif CJK SC</family>
    </prefer>
  </alias>
  <!-- Generic monospace must match the KDE Fixed width font
       (CaskaydiaCove Nerd Font). KDE/Qt and kitty read their own
       settings, but web, Electron and GTK code blocks ask
       fontconfig for plain "monospace": with Noto Sans Mono CJK
       first here, those apps rendered Noto while the rest of the
       system rendered CaskaydiaCove. Noto Sans Mono CJK stays
       behind it purely as glyph fallback for CJK, which
       CaskaydiaCove does not cover. -->
  <alias>
    <family>monospace</family>
    <prefer>
      <family>CaskaydiaCove Nerd Font</family>
      <family>Noto Sans Mono CJK JP</family>
      <family>Noto Sans Mono CJK KR</family>
      <family>Noto Sans Mono CJK SC</family>
    </prefer>
  </alias>
  <alias>
    <family>ui-monospace</family>
    <prefer>
      <family>CaskaydiaCove Nerd Font</family>
      <family>Noto Sans Mono CJK JP</family>
      <family>Noto Sans Mono CJK KR</family>
      <family>Noto Sans Mono CJK SC</family>
    </prefer>
  </alias>

  <!-- Named-family overrides. Generic aliases only help apps that
       ask for sans-serif/monospace. Plenty of apps and web CSS
       stacks ask for a concrete family instead (Arial, Consolas,
       Liberation Mono, DejaVu Sans Mono, Noto Sans, ...), and if
       that family is installed it wins over every generic alias.
       Strong-prepending the UI/mono family here puts it in front
       while keeping the named family in the chain behind it, so
       glyphs the first font lacks still fall through instead of
       turning into tofu. Trade-off, accepted on purpose: a
       document that deliberately sets Arial now renders in the UI
       font with different metrics. Remove this block from
       fonts.conf if that ever matters more than uniformity. -->
  <match target="pattern">
    <test qual="any" name="family"><string>Arial</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans VF</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>Helvetica</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans VF</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>Liberation Sans</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans VF</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>DejaVu Sans</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans VF</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>Noto Sans</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans VF</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>Consolas</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>CaskaydiaCove Nerd Font</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>Menlo</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>CaskaydiaCove Nerd Font</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>Monaco</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>CaskaydiaCove Nerd Font</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>SFMono-Regular</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>CaskaydiaCove Nerd Font</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>Courier New</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>CaskaydiaCove Nerd Font</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>Liberation Mono</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>CaskaydiaCove Nerd Font</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>DejaVu Sans Mono</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>CaskaydiaCove Nerd Font</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>Noto Sans Mono</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>CaskaydiaCove Nerd Font</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>Noto Sans Mono CJK JP</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>CaskaydiaCove Nerd Font</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>Noto Sans Mono CJK KR</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>CaskaydiaCove Nerd Font</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>Noto Sans Mono CJK SC</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>CaskaydiaCove Nerd Font</string></edit>
  </match>

  <!-- Per-language strong prepends, in priority order (fontconfig
       "prepend" keeps document order here, verified locally).
       VF first, static second, Noto fallback last, so a glyph
       the VF does not have falls back to Noto, not to
       AR PL New Sung. -->
  <match target="pattern">
    <test qual="any" name="family"><string>sans-serif</string></test>
    <test qual="any" name="lang" compare="contains"><string>ja</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans VF</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>Noto Sans CJK JP</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>sans-serif</string></test>
    <test qual="any" name="lang" compare="contains"><string>ko</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans VF</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>Noto Sans CJK KR</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>sans-serif</string></test>
    <test qual="any" name="lang" compare="contains"><string>zh-cn</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans VF</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>Noto Sans CJK SC</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>sans-serif</string></test>
    <test qual="any" name="lang" compare="contains"><string>zh-tw</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans TC VF</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>Misans TC VF</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans TC</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>Noto Sans CJK TC</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>sans-serif</string></test>
    <test qual="any" name="lang" compare="contains"><string>zh-hk</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans TC VF</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>Misans TC VF</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans TC</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>Noto Sans CJK TC</string></edit>
  </match>

  <!-- Rendering verified on the author's 15.6" Nyarch laptop:
       grayscale anti-aliasing, no subpixel. Do NOT tick KDE's
       "Exclude range from anti-aliasing" with the default 8-15pt
       range: UI fonts at 9-11pt sit inside it, so it would switch
       anti-aliasing off exactly for the UI. -->
  <match target="font">
    <edit name="antialias" mode="assign"><bool>true</bool></edit>
    <edit name="hinting" mode="assign"><bool>true</bool></edit>
    <edit name="hintstyle" mode="assign"><const>hintslight</const></edit>
    <edit name="rgba" mode="assign"><const>none</const></edit>
    <edit name="lcdfilter" mode="assign"><const>lcdnone</const></edit>
  </match>
</fontconfig>
EOF
echo "Wrote: $FONT_CONF"

echo
echo "== 3. Rebuild cache and verify =="
fc-cache -fv >/dev/null
echo "--- Installed MiSans families (VF should appear if MiSans.zip was used) ---"
fc-list | grep -i "MiSans" | sed 's/:.*style.*//' | sort -u || echo "(none found -- check the zip contents)"
fc-list | grep -i "MiSans.*VF" | sed 's/:.*style.*//' | sort -u || echo "(no VF family found -- check that MiSans.zip, not a static-only zip, was used)"
echo "--- First match per language ---"
for lang in ja ko zh-cn zh-tw; do
    printf '%-6s -> ' "$lang"
    fc-match "sans-serif:lang=$lang"
done
printf '%-6s -> ' "mono"
fc-match "monospace"
echo "--- Does MiSans itself claim ja/ko? (empty = falls back to Noto, expected) ---"
echo "ja: $(fc-list :lang=ja | grep -i MiSans | head -1 || true)"
echo "ko: $(fc-list :lang=ko | grep -i MiSans | head -1 || true)"

echo
echo "== 4. Point KDE at MiSans VF + sync Xft settings =="
UI_FAMILY="MiSans VF"
MONO_FAMILY="CaskaydiaCove Nerd Font"
if command -v kwriteconfig6 >/dev/null 2>&1 && command -v kreadconfig6 >/dev/null 2>&1; then
    KDEGLOBALS="$HOME/.config/kdeglobals"
    if [ -f "$KDEGLOBALS" ]; then
        cp "$KDEGLOBALS" "$KDEGLOBALS.bak.$(date +%Y%m%d-%H%M%S)"
        echo "Backed up kdeglobals to: $KDEGLOBALS.bak.* (timestamped)"
    fi
    CHANGED=0
    ALREADY=0
    # Set every UI key unconditionally, not only keys that happen
    # to mention the previous font: a key left at Noto Sans or at
    # the KDE default is exactly the "default font did not cover
    # this app" hole. Family and canonical size are set (11/9:
    # install-oneui-sans.sh uses 11.5/9.5 because One UI Sans
    # draws ~4% smaller in the same em, and reverting must not
    # leave MiSans oversized); the rest of the Qt font string is
    # kept. The fixed key is
    # pointed at the mono font too, unless it is not installed --
    # pinning a missing family would fall back silently.
    KDE_KEYS=("General font" "General menuFont" "General toolBarFont" "General smallFont" "WM activeFont" "General fixed")
    KDE_TARGETS=("$UI_FAMILY" "$UI_FAMILY" "$UI_FAMILY" "$UI_FAMILY" "$UI_FAMILY" "$MONO_FAMILY")
    KDE_SIZES=(11 11 11 9 11 10)
    MONO_INSTALLED=0
    if fc-list | grep -F "$MONO_FAMILY" >/dev/null; then
        MONO_INSTALLED=1
    fi
    for i in "${!KDE_KEYS[@]}"; do
        group="${KDE_KEYS[$i]%% *}"
        key="${KDE_KEYS[$i]##* }"
        target="${KDE_TARGETS[$i]}"
        if [ "$key" = "fixed" ] && [ "$MONO_INSTALLED" -eq 0 ]; then
            echo "  [General] fixed: left alone, $MONO_FAMILY not installed"
            continue
        fi
        old="$(kreadconfig6 --file kdeglobals --group "$group" --key "$key" 2>/dev/null || true)"
        # Qt font string: family,size,pixelSize,styleHint,weight,...
        # Family AND canonical size are set; pixelSize onward
        # (weight encoding included) is kept byte for byte. The
        # fixed/mono key keeps whatever size it already had.
        rest="${old#*,}"
        case "$rest" in
            *,*) tail="${rest#*,}" ;;
            *)   tail="-1,5,400,0,0,0,0,0" ;;
        esac
        size="${KDE_SIZES[$i]}"
        if [ "$key" = "fixed" ]; then
            case "$rest" in
                [0-9]*) size="${rest%%,*}" ;;
            esac
        fi
        new="$target,$size,$tail"
        if [ "$new" != "$old" ]; then
            kwriteconfig6 --file kdeglobals --group "$group" --key "$key" "$new"
            echo "  [$group] $key: ${old:-(unset)} -> $new"
            CHANGED=$((CHANGED + 1))
        else
            ALREADY=$((ALREADY + 1))
        fi
    done
    if [ "$CHANGED" -eq 0 ]; then
        echo "kdeglobals already on $UI_FAMILY ($ALREADY keys), nothing to swap."
    fi
    kwriteconfig6 --file kdeglobals --group General --key XftAntialias true
    kwriteconfig6 --file kdeglobals --group General --key XftHintStyle hintslight
    kwriteconfig6 --file kdeglobals --group General --key XftSubPixel none
    echo "KDE Xft: antialias=true, hintstyle=hintslight, subpixel=none"
else
    echo "kwriteconfig6/kreadconfig6 not found, skipping KDE sync (fontconfig above still applies)."
fi
echo "--- Rendering actually applied ---"
fc-match -v "sans-serif" | grep -E "antialias:|hintstyle:|rgba:|lcdfilter:" || true
echo "(Subpixel is off here on purpose: rgb/medium looked bad on"
echo " the author's machine. See the header comment.)"

echo
echo
echo "== 5. GTK + GNOME interface fonts (the other default layer) =="
# KDE/Qt read kdeglobals and fontconfig readers read fonts.conf, but
# GTK apps read gtk-font-name from settings.ini and libadwaita /
# portal apps read org.gnome.desktop.interface from dconf. Neither
# follows kdeglobals by itself (kde-gtk-config only syncs when
# System Settings applies a change), so a MiSans/Noto/Cantarell pin
# there survives every other layer of this script. Sync both at
# the canonical 11pt, not whatever size was there (One UI leaves
# 11.5 behind, see above).
for gtkver in gtk-3.0 gtk-4.0; do
    GTK_DIR="$HOME/.config/$gtkver"
    GTK_INI="$GTK_DIR/settings.ini"
    mkdir -p "$GTK_DIR"
    gtk_size=11
    if [ -f "$GTK_INI" ]; then
        cp "$GTK_INI" "$GTK_INI.bak.$(date +%Y%m%d-%H%M%S)"
        if grep -q '^gtk-font-name=' "$GTK_INI"; then
            sed -i "s|^gtk-font-name=.*|gtk-font-name=$UI_FAMILY $gtk_size|" "$GTK_INI"
        elif grep -q '^\[Settings\]' "$GTK_INI"; then
            sed -i "/^\[Settings\]/a gtk-font-name=$UI_FAMILY $gtk_size" "$GTK_INI"
        else
            printf '[Settings]\ngtk-font-name=%s %s\n' "$UI_FAMILY" "$gtk_size" >> "$GTK_INI"
        fi
    else
        printf '[Settings]\ngtk-font-name=%s %s\n' "$UI_FAMILY" "$gtk_size" > "$GTK_INI"
    fi
    echo "  $GTK_INI: gtk-font-name=$UI_FAMILY $gtk_size"
done
if command -v gsettings >/dev/null 2>&1; then
    case "$(gsettings list-schemas 2>/dev/null)" in
        *org.gnome.desktop.interface*)
            gsettings set org.gnome.desktop.interface font-name "$UI_FAMILY 11"
            gsettings set org.gnome.desktop.interface document-font-name "$UI_FAMILY 11"
            if fc-list | grep -F "$MONO_FAMILY" >/dev/null; then
                gsettings set org.gnome.desktop.interface monospace-font-name "$MONO_FAMILY 11"
                echo "  gsettings: font/document = $UI_FAMILY 11, monospace = $MONO_FAMILY 11"
            else
                echo "  gsettings: font/document = $UI_FAMILY 11 (monospace left alone, $MONO_FAMILY not installed)"
            fi
            ;;
        *)
            echo "  gsettings schema org.gnome.desktop.interface not present, skipping dconf sync."
            ;;
    esac
else
    echo "  gsettings not found, skipping dconf sync (GTK settings.ini above still applies)."
fi

echo
echo "Done. Restart open apps to see it. No reboot needed."
echo "KDE apps already running may need a logout/login to pick up"
echo "the new Xft settings."

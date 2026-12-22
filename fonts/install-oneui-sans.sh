#!/usr/bin/env bash
# Install One UI Sans VF (Samsung, from the dm3q firmware dump) on
# Nyarch / Arch and make it the system sans-serif INSTEAD of MiSans VF.
# Counterpart of install-misans.sh: same rendering defaults, same
# backup-then-overwrite fonts.conf, MiSans demoted to last fallback
# instead of deleted, so reverting is just re-running
# install-misans.sh (or restoring the timestamped fonts.conf backup).
#
# TRAP -- family name: the file is OneUISans-VF.ttf, but the family
# inside it is "One UI Sans APP VF" (name ID 16, verified with
# fc-scan on the dm3q dump file). There is no family called
# "One UI Sans VF" or "OneUISansVF" in this file. Putting either of
# those in fonts.conf / KDE silently falls back to the next font and
# looks like the script did nothing. Variable font, wght 100-900,
# named instances 100 Hairline .. 900 Black, default 400 Regular.
#
# Coverage (verified from the cmap of the dump file): Latin incl.
# full Vietnamese, Greek, Cyrillic -- and ZERO CJK / Hangul / kana /
# Arabic / Thai. Unlike MiSans it cannot cover CJK at all, so the
# per-language prepends below put Noto Sans CJK first for
# ja/ko/zh-*, with MiSans VF behind it as glyph fallback. Latin and
# Vietnamese UI text get One UI Sans; CJK text gets Noto.
#
# Rendering defaults are the ones verified on the author's 15.6"
# Nyarch laptop for MiSans (see install-misans.sh): antialias on,
# hintslight, rgba none, lcdnone. Kept identical here so the only
# variable changing is the typeface.
#
# Sizes are NOT kept from MiSans: One UI Sans draws smaller in the
# same em (x-height 510, cap height 711 per 1000 units, vs MiSans
# VF 530 / 740 -- measured from both font files), so at MiSans's
# 11pt it looks ~4% smaller. This script therefore sets canonical
# 11.5pt UI / 9.5pt small in kdeglobals + GTK/GNOME, and
# install-misans.sh sets 11/9 back, so switching fonts either way
# needs no manual size fix. Mono/fixed sizes are left alone.
#
# Usage:
#   ./fonts/install-oneui-sans.sh                # download from dump
#   ./fonts/install-oneui-sans.sh ~/Downloads/OneUISans-VF.ttf
#   ./fonts/install-oneui-sans.sh --sddm         # also sync SDDM greeter
#   ./fonts/install-oneui-sans.sh --dry-run      # print plan, change nothing
set -euo pipefail

FAMILY="One UI Sans APP VF"
FONT_URL="https://dumps.tadiphone.dev/dumps/samsung/dm3q/plain/system/system/fonts/OneUISans-VF.ttf?h=dm3qxxx-user-15-AP3A.240905.015.A2-S918BXXU8DYD9-release-keys"
# sha256 of the file at FONT_URL, verified 2026-12-22. A download
# that does not match is refused: the dump moved or the file changed,
# and silently installing a different font helps nobody. A local
# file passed by hand only warns, in case it is a newer dump.
FONT_SHA256="0367e379c843257d09e8764ee37709cdc546345708f3a8eb0da873108bc388b3"
TARGET_DIR="$HOME/.local/share/fonts/OneUISans"
TARGET_FILE="$TARGET_DIR/OneUISans-VF.ttf"
FONT_CONF="$HOME/.config/fontconfig/fonts.conf"

LOCAL_FILE=""
DO_SDDM=0
DRY_RUN=0
for arg in "$@"; do
    case "$arg" in
        --sddm) DO_SDDM=1 ;;
        --dry-run) DRY_RUN=1 ;;
        -h|--help)
            echo "Usage: $0 [--sddm] [--dry-run] [path/to/OneUISans-VF.ttf]"
            echo "No path = download from the dm3q dump (sha256-pinned)."
            exit 0
            ;;
        -*) echo "Unknown option: $arg" >&2; exit 1 ;;
        *)
            if [ -n "$LOCAL_FILE" ]; then
                echo "Only one font file expected, got extra: $arg" >&2
                exit 1
            fi
            LOCAL_FILE="$arg"
            ;;
    esac
done

command -v fc-cache >/dev/null 2>&1 || { echo "Missing fontconfig (fc-cache)." >&2; exit 1; }
command -v sha256sum >/dev/null 2>&1 || { echo "Missing sha256sum (coreutils)." >&2; exit 1; }
if [ -z "$LOCAL_FILE" ]; then
    command -v curl >/dev/null 2>&1 || { echo "Missing curl. Install it (sudo pacman -S curl) or pass a local .ttf." >&2; exit 1; }
elif [ ! -f "$LOCAL_FILE" ]; then
    echo "Not found: $LOCAL_FILE" >&2
    exit 1
fi

if [ "$DRY_RUN" -eq 1 ]; then
    echo "Dry run, nothing will be changed:"
    if [ -n "$LOCAL_FILE" ]; then
        echo "  font source : $LOCAL_FILE (local file)"
    else
        echo "  font source : $FONT_URL"
        echo "  sha256 pin  : $FONT_SHA256"
    fi
    echo "  install to  : $TARGET_FILE"
    echo "  family name : $FAMILY"
    echo "  fonts.conf  : $FONT_CONF (backed up with timestamp first)"
    echo "  KDE         : all kdeglobals font keys -> $FAMILY (fixed ->"
    echo "                CaskaydiaCove Nerd Font), 11.5/9.5pt, backed up"
    echo "  GTK/GNOME   : gtk-3.0/gtk-4.0 settings.ini gtk-font-name +"
    echo "                gsettings interface fonts -> $FAMILY / CaskaydiaCove"
    echo "  Plasma      : MiSans VF -> $FAMILY in appletsrc widget fonts"
    echo "                (digital clock, KVitals, ...; backed up first,"
    echo "                plasmashell stopped/restarted around the edit)"
if [ "$DO_SDDM" -eq 1 ]; then
        echo "  SDDM        : /usr/share/fonts/OneUISans + /etc/fonts/local.conf"
        echo "                + /etc/sddm.conf.d/99-font.conf (Font=$FAMILY)"
    else
        echo "  SDDM        : untouched (pass --sddm to sync the greeter too)"
    fi
    exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "== 1. Get the font =="
if [ -n "$LOCAL_FILE" ]; then
    cp "$LOCAL_FILE" "$TMP/OneUISans-VF.ttf"
    echo "Using local file: $LOCAL_FILE"
else
    echo "Downloading: $FONT_URL"
    curl -fL --progress-bar -o "$TMP/OneUISans-VF.ttf" "$FONT_URL"
fi
ACTUAL_SHA="$(sha256sum "$TMP/OneUISans-VF.ttf" | awk '{print $1}')"
if [ "$ACTUAL_SHA" != "$FONT_SHA256" ]; then
    if [ -n "$LOCAL_FILE" ]; then
        echo "WARNING: sha256 differs from the pinned dm3q dump file." >&2
        echo "  pinned: $FONT_SHA256" >&2
        echo "  actual: $ACTUAL_SHA" >&2
        echo "Continuing anyway (local file, your call) -- family check below still applies." >&2
    else
        echo "ERROR: downloaded file sha256 mismatch, refusing to install." >&2
        echo "  pinned: $FONT_SHA256" >&2
        echo "  actual: $ACTUAL_SHA" >&2
        echo "The dump may have moved. Download the .ttf by hand, check it," >&2
        echo "then pass it as an argument to this script." >&2
        exit 1
    fi
else
    echo "sha256 OK: $ACTUAL_SHA"
fi
# Family check: catches "right filename, wrong font" before anything
# is written. fc-scan prints one block per named instance.
# Two pipe traps avoided here: grep without -q (grep -q exits on
# first match, fc-scan dies on SIGPIPE, pipefail then reports the
# check as failed), and a throwaway empty fontconfig so a broken
# user fonts.conf cannot poison fc-scan's exit code.
if command -v fc-scan >/dev/null 2>&1; then
    printf '<?xml version="1.0"?>\n<fontconfig></fontconfig>\n' > "$TMP/empty-fonts.conf"
    if ! FONTCONFIG_FILE="$TMP/empty-fonts.conf" fc-scan "$TMP/OneUISans-VF.ttf" | grep -F "$FAMILY" >/dev/null; then
        echo "ERROR: this file has no family \"$FAMILY\" (fc-scan says otherwise)." >&2
        echo "Refusing to write a fonts.conf pointing at a missing family." >&2
        exit 1
    fi
    echo "Family check OK: $FAMILY"
fi
install -Dm644 "$TMP/OneUISans-VF.ttf" "$TARGET_FILE"
echo "Installed: $TARGET_FILE"

echo
echo "== 2. Write fontconfig ($FAMILY first, Noto CJK for CJK, MiSans last) =="
mkdir -p "$HOME/.config/fontconfig"
if [ -f "$FONT_CONF" ]; then
    BACKUP="$FONT_CONF.bak.$(date +%Y%m%d-%H%M%S)"
    cp "$FONT_CONF" "$BACKUP"
    echo "Backed up previous fonts.conf to: $BACKUP"
fi

# NOTE: no double hyphen inside the XML comments below -- XML
# forbids it there, fontconfig then rejects the whole file and
# every match silently falls back to Noto. (Caught in sandbox test.)
cat > "$FONT_CONF" <<'EOF'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <!-- One UI Sans APP VF first for Latin/Vietnamese/Greek/Cyrillic.
       The family name really is "One UI Sans APP VF", not
       "One UI Sans VF", not "OneUISansVF" (those match nothing and
       silently fall back). It has no CJK/Hangul/kana glyphs at all,
       so Noto Sans CJK sits right behind it and the per-language
       prepends below put Noto CJK first for ja/ko/zh-*.
       MiSans VF / MiSans TC VF are kept only as last-resort glyph
       fallback, demoted behind Noto, NOT deleted: re-running
       install-misans.sh restores the old setup. -->
  <alias>
    <family>sans-serif</family>
    <prefer>
      <family>One UI Sans APP VF</family>
      <family>Noto Sans</family>
      <family>Noto Sans CJK JP</family>
      <family>Noto Sans CJK KR</family>
      <family>Noto Sans CJK SC</family>
      <family>Noto Sans CJK TC</family>
      <family>MiSans VF</family>
      <family>MiSans TC VF</family>
      <family>MiSans</family>
      <family>MiSans TC</family>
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
    <edit name="family" mode="prepend" binding="strong"><string>One UI Sans APP VF</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>Helvetica</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>One UI Sans APP VF</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>Liberation Sans</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>One UI Sans APP VF</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>DejaVu Sans</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>One UI Sans APP VF</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>Noto Sans</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>One UI Sans APP VF</string></edit>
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
       "prepend" keeps document order here, verified locally with
       install-misans.sh). Vietnamese pinned to One UI Sans so a
       lang=vi pattern cannot drift to Noto; CJK languages pinned
       to Noto CJK because One UI Sans has no glyphs for them:
       without this, fc-match sans-serif:lang=ja would still name
       One UI Sans first and every glyph would fall through. -->
  <match target="pattern">
    <test qual="any" name="family"><string>sans-serif</string></test>
    <test qual="any" name="lang" compare="contains"><string>vi</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>One UI Sans APP VF</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>Noto Sans</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>sans-serif</string></test>
    <test qual="any" name="lang" compare="contains"><string>ja</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>Noto Sans CJK JP</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans VF</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>sans-serif</string></test>
    <test qual="any" name="lang" compare="contains"><string>ko</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>Noto Sans CJK KR</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans VF</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>sans-serif</string></test>
    <test qual="any" name="lang" compare="contains"><string>zh-cn</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>Noto Sans CJK SC</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans VF</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>sans-serif</string></test>
    <test qual="any" name="lang" compare="contains"><string>zh-tw</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>Noto Sans CJK TC</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans TC VF</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>Misans TC VF</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans TC</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>sans-serif</string></test>
    <test qual="any" name="lang" compare="contains"><string>zh-hk</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>Noto Sans CJK TC</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans TC VF</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>Misans TC VF</string></edit>
    <edit name="family" mode="prepend" binding="strong"><string>MiSans TC</string></edit>
  </match>

  <!-- Rendering verified on the author's 15.6" Nyarch laptop:
       grayscale anti-aliasing, no subpixel, hintslight. Same as
       install-misans.sh on purpose. Do NOT tick KDE's
       "Exclude range from anti-aliasing" with the default 8-15pt
       range: UI fonts at 9-11pt sit inside it. -->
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
fc-cache -f >/dev/null
# grep without -q on purpose: see the SIGPIPE/pipefail note above.
if fc-list | grep -F "$FAMILY" >/dev/null; then
    echo "fc-list sees: $FAMILY"
else
    echo "ERROR: fc-list does not see \"$FAMILY\" after fc-cache." >&2
    echo "Check $TARGET_FILE exists and ~/.local/share/fonts is scanned." >&2
    exit 1
fi
echo "--- First match per language (vi = One UI Sans, CJK = Noto) ---"
for lang in vi ja ko zh-cn zh-tw; do
    printf '%-6s -> ' "$lang"
    fc-match "sans-serif:lang=$lang"
done
printf '%-6s -> ' "plain"
fc-match "sans-serif"
printf '%-6s -> ' "mono"
fc-match "monospace"
echo "--- Variable weights resolve (regular vs bold instance) ---"
fc-match "$FAMILY"
fc-match "$FAMILY:bold"
echo "--- Rendering actually applied ---"
fc-match -v "sans-serif" | grep -E "antialias:|hintstyle:|rgba:|lcdfilter:" || true

echo
echo "== 4. Point KDE at $FAMILY (11.5pt UI, 9.5pt small) =="
if command -v kwriteconfig6 >/dev/null 2>&1 && command -v kreadconfig6 >/dev/null 2>&1; then
    KDEGLOBALS="$HOME/.config/kdeglobals"
    if [ -f "$KDEGLOBALS" ]; then
        KDE_BACKUP="$KDEGLOBALS.bak.$(date +%Y%m%d-%H%M%S)"
        cp "$KDEGLOBALS" "$KDE_BACKUP"
        echo "Backed up kdeglobals to: $KDE_BACKUP"
    fi
    CHANGED=0
    ALREADY=0
    UI_FAMILY="$FAMILY"
    MONO_FAMILY="CaskaydiaCove Nerd Font"
    # Set every UI key unconditionally, not only keys that happen
    # to mention the previous font: a key left at Noto Sans or at
    # the KDE default is exactly the "default font did not cover
    # this app" hole. Family and canonical size are set (11.5/9.5,
    # see the header: One UI draws ~4% smaller than MiSans in the
    # same em); the rest of the Qt font string is kept. The fixed key is
    # pointed at the mono font too, unless it is not installed --
    # pinning a missing family would fall back silently.
    KDE_KEYS=("General font" "General menuFont" "General toolBarFont" "General smallFont" "WM activeFont" "General fixed")
    KDE_TARGETS=("$UI_FAMILY" "$UI_FAMILY" "$UI_FAMILY" "$UI_FAMILY" "$UI_FAMILY" "$MONO_FAMILY")
    KDE_SIZES=(11.5 11.5 11.5 9.5 11.5 10)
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
    echo "kwriteconfig6/kreadconfig6 not found, skipping KDE swap."
    echo "Set it by hand: System Settings > Appearance > Fonts >"
    echo "interface font = $FAMILY (11.5pt, small 9.5pt)."
fi

echo
echo "== 4b. Plasma widgets that pin their own font =="
# kdeglobals is NOT the whole story: widgets like the digital clock
# (fontFamily under [Configuration][Appearance], used when
# autoFontAndSize=false) and KVitals (its own Font setting) store a
# family name per applet instance in appletsrc. If that name is
# "MiSans VF" the widget keeps MiSans no matter what kdeglobals or
# fontconfig say -- found 2026-12-23, clock + KVitals stayed MiSans
# after the first run of this script. So swap the family there too.
APPLETSRC="$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"
if [ -f "$APPLETSRC" ] && grep -F "MiSans" "$APPLETSRC" >/dev/null; then
    echo "Pinned MiSans found in $APPLETSRC:"
    grep -n "MiSans" "$APPLETSRC" | sed 's/^/  /'
    APPLETSRC_BACKUP="$APPLETSRC.bak.$(date +%Y%m%d-%H%M%S)"
    cp "$APPLETSRC" "$APPLETSRC_BACKUP"
    echo "Backed up appletsrc to: $APPLETSRC_BACKUP"
    # plasmashell holds appletsrc in memory and rewrites it on exit,
    # so editing the file under a running shell gets silently
    # reverted. Stop the shell, edit, start it again. The panel and
    # desktop disappear for a few seconds; open apps are untouched.
    PLASMA_STOPPED=0
    if pgrep -x plasmashell >/dev/null 2>&1; then
        echo "Stopping plasmashell for the edit (panel blinks out briefly)..."
        if systemctl --user stop plasma-plasmashell.service 2>/dev/null; then
            PLASMA_STOPPED=1
        else
            echo "WARNING: could not stop plasma-plasmashell.service." >&2
        fi
    fi
    if pgrep -x plasmashell >/dev/null 2>&1; then
        echo "WARNING: plasmashell still running, NOT editing appletsrc" >&2
        echo "(it would overwrite the edit on exit). Change the font by" >&2
        echo "hand instead: right-click the clock / KVitals > Configure" >&2
        echo "> font = $FAMILY. Backup kept at $APPLETSRC_BACKUP" >&2
    else
        # Longest names first so "MiSans TC VF" is not half-eaten by
        # the plain "MiSans" rule.
        sed -i \
            -e "s/MiSans TC VF/$FAMILY/g" \
            -e "s/Misans TC VF/$FAMILY/g" \
            -e "s/MiSans VF/$FAMILY/g" \
            -e "s/MiSans/$FAMILY/g" \
            "$APPLETSRC"
        if grep -F "MiSans" "$APPLETSRC" >/dev/null; then
            echo "WARNING: MiSans still present in appletsrc after edit:" >&2
            grep -n "MiSans" "$APPLETSRC" >&2 || true
        else
            echo "Widget fonts swapped: MiSans -> $FAMILY in appletsrc"
        fi
    fi
    if [ "$PLASMA_STOPPED" -eq 1 ]; then
        echo "Starting plasmashell again..."
        if ! systemctl --user start plasma-plasmashell.service 2>/dev/null; then
            echo "WARNING: plasmashell did not restart via systemd." >&2
            echo "Start it by hand:  systemctl --user start plasma-plasmashell" >&2
            echo "               or:  kstart plasmashell" >&2
        fi
    fi
elif [ -f "$APPLETSRC" ]; then
    echo "No MiSans pinned in appletsrc, widgets already follow KDE."
else
    echo "No appletsrc found, nothing to swap for Plasma widgets."
fi

UI_FAMILY="$FAMILY"
MONO_FAMILY="CaskaydiaCove Nerd Font"

echo
echo "== 4c. GTK + GNOME interface fonts (the other default layer) =="
# KDE/Qt read kdeglobals and fontconfig readers read fonts.conf, but
# GTK apps read gtk-font-name from settings.ini and libadwaita /
# portal apps read org.gnome.desktop.interface from dconf. Neither
# follows kdeglobals by itself (kde-gtk-config only syncs when
# System Settings applies a change), so a MiSans/Noto/Cantarell pin
# there survives every other layer of this script. Sync both at
# the canonical 11.5pt (see header), not whatever size was there.
for gtkver in gtk-3.0 gtk-4.0; do
    GTK_DIR="$HOME/.config/$gtkver"
    GTK_INI="$GTK_DIR/settings.ini"
    mkdir -p "$GTK_DIR"
    gtk_size=11.5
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
            gsettings set org.gnome.desktop.interface font-name "$UI_FAMILY 11.5"
            gsettings set org.gnome.desktop.interface document-font-name "$UI_FAMILY 11.5"
            if fc-list | grep -F "$MONO_FAMILY" >/dev/null; then
                gsettings set org.gnome.desktop.interface monospace-font-name "$MONO_FAMILY 11"
                echo "  gsettings: font/document = $UI_FAMILY 11.5, monospace = $MONO_FAMILY 11"
            else
                echo "  gsettings: font/document = $UI_FAMILY 11.5 (monospace left alone, $MONO_FAMILY not installed)"
            fi
            ;;
        *)
            echo "  gsettings schema org.gnome.desktop.interface not present, skipping dconf sync."
            ;;
    esac
else
    echo "  gsettings not found, skipping dconf sync (GTK settings.ini above still applies)."
fi

if [ "$DO_SDDM" -eq 1 ]; then
    echo
    echo "== 5. Sync SDDM greeter (system-wide, needs sudo) =="
    # SDDM runs before login: it cannot read ~/.local/share/fonts or
    # the user's kdeglobals, only system fonts + its own config.
    # Same shape as install-sddm-misans-font.fish, One UI Sans flavour.
    # The 99-hidpi.conf scale file from that script is left untouched.
    sudo mkdir -p /usr/share/fonts/OneUISans
    sudo cp "$TARGET_FILE" /usr/share/fonts/OneUISans/
    echo "Copied font to /usr/share/fonts/OneUISans/"
    if [ -f /etc/fonts/local.conf ]; then
        SDDM_BACKUP="/etc/fonts/local.conf.bak.$(date +%Y%m%d-%H%M%S)"
        sudo cp /etc/fonts/local.conf "$SDDM_BACKUP"
        echo "Backed up /etc/fonts/local.conf to: $SDDM_BACKUP"
    fi
    sudo cp "$FONT_CONF" /etc/fonts/local.conf
    echo "Wrote /etc/fonts/local.conf from $FONT_CONF"
    sudo fc-cache -f >/dev/null
    sudo mkdir -p /etc/sddm.conf.d
    printf '[Theme]\nFont=%s\n' "$FAMILY" | sudo tee /etc/sddm.conf.d/99-font.conf >/dev/null
    echo "Wrote /etc/sddm.conf.d/99-font.conf:"
    cat /etc/sddm.conf.d/99-font.conf
    echo "SDDM NOT restarted (that would log out this session)."
    echo "Preview: sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/breeze"
    echo "Real greeter font/scale only verify on logout/reboot."
fi

echo
echo "Done. Restart open apps; KDE UI font + Xft may need logout/login."
echo "Revert: ./fonts/install-misans.sh ~/Downloads/MiSans.zip"
echo "        (plus fish fonts/install-sddm-misans-font.fish if --sddm was used)"
echo "Note: anything else that hard-codes the MiSans family name"
echo "(browser font-forcing extensions, per-app font settings) keeps"
echo "using MiSans until that setting is changed too -- this script"
echo "moves fontconfig + KDE + Plasma widgets + GTK/GNOME (+ SDDM)."

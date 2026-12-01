#!/usr/bin/env fish
# One-time setup: point KDE Material You Colors' on_change_hook at the
# native Antigravity pywal script, so every wallpaper change pops a
# notification with the 3 Appearance values to paste (10 seconds).
#
# Why native: the Codex route themes the sidebar, the conversation and
# Settings, but the Automations/Customizations pages render in a frame
# its daemon never injects into (main page + plugin://swarm-- iframes
# only) -- toggle OFF + native Appearance is the only perfect state.
# Turn the "Codex Light & Dark Theme" toggle OFF in Settings ->
# Codex Theme first, then run this once.
#
# Usage:
#   fish ~/nyarch-utilities/pywal/install-pywal-antigravity-hook.fish

set -l conf ~/.config/kde-material-you-colors/config.conf
set -l hook 'python3 /home/dh6k/nyarch-utilities/pywal/sync-pywal-antigravity-native.py'

if not test -f $conf
    echo "no $conf -- is kde-material-you-colors installed?"
    exit 1
end

# Hiệu chỉnh: repo đã dời script vào pywal/ (2026-12-01). Sửa luôn
# đường dẫn cũ trong config trước khi làm gì khác.
sed -i "s|/home/dh6k/nyarch-utilities/sync-pywal-|/home/dh6k/nyarch-utilities/pywal/sync-pywal-|g" $conf

if grep -q 'pywal/sync-pywal-antigravity-native.py' $conf
    echo "hook already points at the native script, nothing to do:"
    grep '^on_change_hook' $conf
    exit 0
end

if grep -q '^on_change_hook' $conf
    if grep -q 'sync-pywal-ytm-rs.py' $conf
        # giữ phần ytm-rs đã nối sau ';', chỉ thay đoạn Antigravity/codex
        sed -i "s|^on_change_hook.*|on_change_hook = $hook; python3 /home/dh6k/nyarch-utilities/pywal/sync-pywal-ytm-rs.py|" $conf
    else
        # replace any existing hook (e.g. one pointing at the codex script)
        sed -i "s|^on_change_hook.*|on_change_hook = $hook|" $conf
    end
else if grep -q '^\[CUSTOM\]' $conf
    sed -i "/^\[CUSTOM\]/a on_change_hook = $hook" $conf
else
    printf '\n[CUSTOM]\non_change_hook = %s\n' $hook >> $conf
end

echo "hook set in $conf:"
grep '^on_change_hook' $conf
echo "If it does not fire on the next wallpaper change, restart the Material You daemon once."

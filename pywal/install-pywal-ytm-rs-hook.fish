#!/usr/bin/env fish
# One-time setup: add the ytm-rs pywal sync to KDE Material You Colors'
# on_change_hook, so every wallpaper change rewrites
# ~/.local/share/ytm-rs/theme.conf (ytm-rs follows it live, no restart).
#
# There is only ONE on_change_hook, and it is already taken by the
# Antigravity script -- so this appends with ';' instead of replacing
# it. Material You runs the hook with shell=True, so chaining works.
# If no hook is set yet, it sets one with just the ytm-rs script.
# Running this twice is a no-op: it will not append a second copy.
#
# Usage:
#   fish ~/nyarch-utilities/pywal/install-pywal-ytm-rs-hook.fish

set -l conf ~/.config/kde-material-you-colors/config.conf
set -l script 'python3 /home/dh6k/nyarch-utilities/pywal/sync-pywal-ytm-rs.py'

if not test -f $conf
    echo "no $conf -- is kde-material-you-colors installed?"
    exit 1
end

# Hiệu chỉnh: repo đã dời script vào pywal/ (2026-12-01). Sửa luôn
# đường dẫn cũ trong config trước khi kiểm tra, để lần chạy lại này
# tự sửa hook cũ thay vì tưởng đã có rồi rồi bỏ qua.
sed -i "s|/home/dh6k/nyarch-utilities/sync-pywal-|/home/dh6k/nyarch-utilities/pywal/sync-pywal-|g" $conf

if grep -q 'pywal/sync-pywal-ytm-rs.py' $conf
    echo "hook already includes sync-pywal-ytm-rs.py, nothing to do:"
    grep '^on_change_hook' $conf
    exit 0
end

if grep -q '^on_change_hook' $conf
    # append to the existing hook (e.g. the Antigravity one), keep it first
    sed -i "s|^on_change_hook.*|&; $script|" $conf
else if grep -q '^\[CUSTOM\]' $conf
    sed -i "/^\[CUSTOM\]/a on_change_hook = $script" $conf
else
    printf '\n[CUSTOM]\non_change_hook = %s\n' $script >> $conf
end

echo "hook set in $conf:"
grep '^on_change_hook' $conf
echo "If it does not fire on the next wallpaper change, restart the Material You daemon once."
echo "In ytm-rs, pick Settings -> Appearance -> Accent colour -> From file once."

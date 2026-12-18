#!/usr/bin/env fish
# ytm-rs nightly qua pacman, không qua AUR:
# AUR ytm-rs-nightly-bin chỉ cập nhật khi maintainer bump tay (từng kẹt
# ở bản 09/12/2026 trong khi upstream đã ra nightly 16/12), còn script
# này lấy thẳng .pkg.tar.zst của nightly release mới nhất trên GitHub
# rồi pacman -U. Binary upstream nên Last.fm còn nguyên.
#
# Dùng:
#   fish apps/update-ytm-rs-nightly.fish --dry-run  # xem trước, không đổi gì
#   fish apps/update-ytm-rs-nightly.fish --migrate  # lần đầu: backup data,
#                                                   # gỡ bản user, cài package
#   fish apps/update-ytm-rs-nightly.fish            # lên nightly mới nhất
# Cần: curl, jq

set -g dry_run 0
if contains -- --dry-run $argv
    set -g dry_run 1
end

if not command -q jq
    echo "Thiếu jq: sudo pacman -S jq"
    exit 1
end

if pgrep -x ytm-rs >/dev/null
    echo "ytm-rs đang chạy. Đóng app (kể cả tray) rồi chạy lại."
    if test $dry_run -eq 0
        exit 1
    end
end

# Lần đầu chuyển từ bản user (~/.local/lib) sang package:
# không gỡ là ~/.local/bin đè /usr/bin, cài xong vẫn chạy bản cũ.
# Settings (~/.local/share/ytm-rs, gồm theme.conf của pywal sync)
# và đăng nhập trong keyring được giữ nguyên.
if test -x ~/.local/lib/ytm-rs/install.sh
    if contains -- --migrate $argv
        if test $dry_run -eq 1
            echo "[dry-run] backup ~/.local/share/ytm-rs, rồi ~/.local/lib/ytm-rs/install.sh --uninstall"
        else
            if test -d ~/.local/share/ytm-rs
                set -l backup ~/.local/share/ytm-rs.backup-(date +%Y%m%d-%H%M)
                cp -a ~/.local/share/ytm-rs $backup
                echo "Backup data: $backup"
            end
            ~/.local/lib/ytm-rs/install.sh --uninstall
            or exit 1
        end
    else
        echo "Còn bản user ở ~/.local/lib/ytm-rs. Chạy lại với --migrate để chuyển."
        exit 1
    end
end

set -l json (curl -fsSL "https://api.github.com/repos/grapedjuice/ytm-rs/releases?per_page=15")
or begin
    echo "Không gọi được GitHub API (rate limit 60 req/giờ/IP nếu không token)."
    exit 1
end

set -l tag (printf '%s' $json | jq -r '[.[] | select(.prerelease and (.tag_name | contains("nightly")))][0].tag_name // empty')
set -l asset_name (printf '%s' $json | jq -r '[.[] | select(.prerelease and (.tag_name | contains("nightly")))][0].assets[] | select(.name | endswith(".pkg.tar.zst")) | .name' | head -1)
set -l asset_url (printf '%s' $json | jq -r '[.[] | select(.prerelease and (.tag_name | contains("nightly")))][0].assets[] | select(.name | endswith(".pkg.tar.zst")) | .browser_download_url' | head -1)
set -l asset_digest (printf '%s' $json | jq -r '[.[] | select(.prerelease and (.tag_name | contains("nightly")))][0].assets[] | select(.name | endswith(".pkg.tar.zst")) | .digest // empty' | head -1)

if test -z "$tag" -o -z "$asset_url"
    echo "Không tìm thấy nightly release kèm .pkg.tar.zst trong 15 release gần nhất."
    exit 1
end

echo "Nightly mới nhất : $tag"
echo "Asset            : $asset_name"
echo "Đang cài         : "(pacman -Q ytm-rs 2>/dev/null; or echo "chưa có package ytm-rs")

# Tag v0.4.3-nightly.20261218 <-> pacman 1:0.4.3nightly.20261218-1
set -l want (string replace -r '^v' '' -- $tag | string replace -- '-nightly.' 'nightly.')
set -l installed_q (pacman -Q ytm-rs 2>/dev/null)
if test -n "$installed_q"
    set -l installed_ver (string split ' ' -- $installed_q)[2]
    set installed_ver (string replace -r '^[0-9]+:' '' -- $installed_ver | string replace -r '-[0-9]+$' '')
    if test "$installed_ver" = "$want"
        echo "Đã ở nightly mới nhất ($want), không cần cài lại."
        exit 0
    end
end

if test $dry_run -eq 1
    echo "[dry-run] tải $asset_url"
    echo "[dry-run] sudo pacman -U ~/.cache/ytm-rs-nightly/$asset_name"
    exit 0
end

set -l cache ~/.cache/ytm-rs-nightly
mkdir -p $cache
set -l expected_sha ""
if test -n "$asset_digest"
    set expected_sha (string replace -- 'sha256:' '' $asset_digest)
end

# File cache co san ma sai digest (tai dut lan truoc) thi bo, tai lai.
if test -f $cache/$asset_name -a -n "$expected_sha"
    if test (sha256sum $cache/$asset_name | cut -d' ' -f1) != "$expected_sha"
        echo "Cache $asset_name sai sha256, xóa để tải lại."
        rm -f $cache/$asset_name
    end
end

if not test -f $cache/$asset_name
    echo "Tải $asset_name ..."
    curl -fL -o $cache/$asset_name.part $asset_url
    or begin
        rm -f $cache/$asset_name.part
        exit 1
    end
    if test -n "$expected_sha"
        if test (sha256sum $cache/$asset_name.part | cut -d' ' -f1) != "$expected_sha"
            echo "File tải về sai sha256 (kỳ vọng $expected_sha), không cài."
            rm -f $cache/$asset_name.part
            exit 1
        end
    end
    mv $cache/$asset_name.part $cache/$asset_name
end

sudo pacman -U $cache/$asset_name
or exit 1

echo
echo "Xong: "(pacman -Q ytm-rs)" — "(command -v ytm-rs)
echo "Jam handler: "(xdg-mime query default x-scheme-handler/ytm-rs)
echo "Nhớ bật lại autostart trong Settings nếu cần, và chạy lại script này khi muốn lên nightly mới."

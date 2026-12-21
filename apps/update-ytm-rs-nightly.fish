#!/usr/bin/env fish
# ytm-rs (nay hiển thị là Aeri) qua pacman, không qua AUR:
# AUR ytm-rs-nightly-bin chỉ cập nhật khi maintainer bump tay (từng kẹt
# ở bản 09/12/2026 trong khi upstream đã ra nightly 16/12), còn script
# này lấy thẳng .pkg.tar.zst từ GitHub releases rồi pacman -U. Binary
# upstream nên Last.fm còn nguyên.
#
# Script xét TẤT CẢ release gần nhất, cả stable lẫn nightly, chọn bản
# có version cao nhất (so bằng vercmp của pacman) và chỉ cài khi bản đó
# mới hơn bản đang cài — không bao giờ downgrade. Ví dụ stable 0.5.0
# thắng nightly 0.4.3nightly.20261220, còn nightly của đời sau lại
# thắng stable đời trước.
#
# Dùng:
#   fish apps/update-ytm-rs-nightly.fish --dry-run  # xem trước, không đổi gì
#   fish apps/update-ytm-rs-nightly.fish --migrate  # lần đầu: backup data,
#                                                   # gỡ bản user, cài package
#   fish apps/update-ytm-rs-nightly.fish            # lên bản mới nhất
# Cần: curl, jq, vercmp (có sẵn trong gói pacman)

set -g dry_run 0
if contains -- --dry-run $argv
    set -g dry_run 1
end

if not command -q jq
    echo "Thiếu jq: sudo pacman -S jq"
    exit 1
end
if not command -q vercmp
    echo "Thiếu vercmp (thường có sẵn trong gói pacman)."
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

set -l json (curl -fsSL "https://api.github.com/repos/grapedjuice/ytm-rs/releases?per_page=30")
or begin
    echo "Không gọi được GitHub API (rate limit 60 req/giờ/IP nếu không token)."
    exit 1
end

# Mỗi release (stable lẫn nightly, bỏ draft) kèm .pkg.tar.zst thành một
# dòng TSV: tag, kênh, tên asset, URL, digest. Release từ khi đổi tên
# Aeri có cả asset aeri-* lẫn bản sao ytm-rs-* giống hệt — ưu tiên aeri-*.
set -l candidates (printf '%s' $json | jq -r '
    .[]
    | select(.draft | not)
    | (.assets // []
       | map(select(.name | endswith(".pkg.tar.zst")))
       | sort_by(if .name | startswith("aeri-") then 0 else 1 end)
       | .[0]) as $asset
    | select($asset != null)
    | [ .tag_name,
        (if .tag_name | contains("nightly") then "nightly"
         elif .prerelease then "prerelease"
         else "stable" end),
        $asset.name,
        $asset.browser_download_url,
        ($asset.digest // "") ]
    | @tsv')

if test (count $candidates) -eq 0
    echo "Không tìm thấy release nào kèm .pkg.tar.zst trong 30 release gần nhất."
    exit 1
end

# Chọn bản version cao nhất theo vercmp, không theo ngày đăng: stable
# hotfix đăng sau một nightly đời mới hơn vẫn không được thắng.
# Version lấy từ tên asset, đúng pkgver trong package:
#   aeri-0.5.0-1-x86_64.pkg.tar.zst                  -> 0.5.0
#   ytm-rs-0.4.3nightly.20261218-1-x86_64.pkg.tar.zst -> 0.4.3nightly.20261218
set -l tag ""
set -l channel ""
set -l asset_name ""
set -l asset_url ""
set -l asset_digest ""
set -l want ""
for line in $candidates
    set -l f (string split \t -- $line)
    # Pattern bắt đầu bằng '-' phải có '--' đứng trước, không là fish
    # hiểu thành option và ver thành rỗng (lỗi dry-run 21/12/2026).
    set -l ver (string replace -r '^(aeri|ytm-rs)-' '' -- $f[3] | string replace -r -- '-[0-9]+-x86_64\.pkg\.tar\.zst$' '')
    if test -z "$ver"
        echo "Không đọc được version từ tên asset: $f[3]"
        exit 1
    end
    if test -z "$want"; or test (vercmp $ver $want) -gt 0
        set tag $f[1]
        set channel $f[2]
        set asset_name $f[3]
        set asset_url $f[4]
        set asset_digest $f[5]
        set want $ver
    end
end

echo "Bản mới nhất     : $tag ($channel)"
echo "Asset            : $asset_name"
echo "Đang cài         : "(pacman -Q ytm-rs 2>/dev/null; or echo "chưa có package ytm-rs")

# Chỉ cài khi mới hơn bản đang có. vercmp hiểu 0.4.3nightly.<date> cũ
# hơn 0.4.3 stable, và 0.5.0 mới hơn mọi 0.4.3nightly.*.
set -l installed_q (pacman -Q ytm-rs 2>/dev/null)
if test -n "$installed_q"
    set -l installed_ver (string split ' ' -- $installed_q)[2]
    set installed_ver (string replace -r '^[0-9]+:' '' -- $installed_ver | string replace -r -- '-[0-9]+$' '')
    if test -z "$installed_ver"
        echo "Không đọc được version đang cài từ: $installed_q"
        exit 1
    end
    set -l cmp (vercmp $want $installed_ver)
    if test "$cmp" -eq 0
        echo "Đã ở bản mới nhất ($want), không cần cài lại."
        exit 0
    else if test "$cmp" -lt 0
        echo "Bản đang cài ($installed_ver) còn mới hơn bản mới nhất trên GitHub ($want), không downgrade."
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
echo "Nhớ bật lại autostart trong Settings nếu cần, và chạy lại script này khi muốn lên bản mới."

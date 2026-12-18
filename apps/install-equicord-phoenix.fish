#!/usr/bin/env fish
# install-equicord-phoenix.fish — Equicord-2 (Equicord/Equicord-2) cho
# Discord Phoenix trên Nyarch, đường devbuild: tải libequicord.so build sẵn
# từ release `devbuild` của upstream + tạo launcher, không build từ source.
#
# Bối cảnh, nói thẳng:
#   - Equicord-2 KHÔNG phải app đứng riêng và không phải Equicord bản
#     Electron cũ. Nó là loader nạp vào Discord Phoenix (client native
#     Rust của Discord) qua LD_PRELOAD. Không có Phoenix thì file .so
#     này không làm gì cả.
#   - Upstream ghi rõ: chưa production-ready, không có release ổn định.
#     Release `devbuild` được CI build lại từ `main` mỗi lần push, tag
#     `devbuild` bị force-move theo commit mới nhất — nên "update" ở đây
#     là chạy lại script này để tải bản mới, không có số version để pin.
#   - Linux hiện mới có plugins / gateway events / settings pages;
#     message hooks, REST, toasts, typing hook, devtools chưa port.
#   - Client mod vi phạm ToS của Discord (upstream tự ghi trong README).
#     Rủi ro tài khoản là của người chạy script.
#   - Phoenix update có thể làm loader gãy locator bất cứ lúc nào.
#     Launcher gốc của Phoenix được giữ nguyên để fallback: mở
#     `discord-phoenix` thường là không có Equicord.
#   - Đừng preload chồng Sunbird vào cùng một bản Phoenix [Inference:
#     hai loader cùng hook một process dễ giẫm nhau]. Gói AUR
#     `discord-phoenix` đã patch sẵn account access gate nên không cần
#     Sunbird để mở gate nữa.
#
# Script này làm gì:
#   1. Tìm Discord Phoenix (PATH, /opt/discord-phoenix/...). Chưa có thì
#      cài gói AUR `discord-phoenix` bằng paru/yay nếu có helper;
#      không có helper thì dừng và in lệnh cài tay. `--skip-phoenix`
#      bỏ qua bước này (launcher vẫn trỏ /usr/bin/discord-phoenix).
#   2. Tải libequicord.so từ release devbuild vào file tạm, kiểm tra là
#      ELF và dung lượng hợp lý, rồi mới thay bản cũ (bản cũ giữ ở
#      libequicord.so.bak). Tải lỗi thì bản cũ còn nguyên.
#   3. Ghi launcher: ~/.local/bin/discord-phoenix-equicord (CLI) và
#      ~/.local/share/applications/discord-phoenix-equicord.desktop.
#      Cả hai đều chạy: env LD_PRELOAD=<lib> <phoenix>
#   4. Ghi ~/.local/share/equicord/devbuild-info.txt (URL, sha256,
#      ngày tải, đường Phoenix) để biết đang chạy bản tải lúc nào.
#      Log của loader: ~/.local/share/equicord/equicord.log
#
# Cách dùng (fish, trên Nyarch, từ gốc repo):
#   fish apps/install-equicord-phoenix.fish --dry-run  # xem trước
#   fish apps/install-equicord-phoenix.fish            # cài / update
#   fish apps/install-equicord-phoenix.fish --check    # kiểm tra, không đổi gì
#   fish apps/install-equicord-phoenix.fish --launch   # cài xong mở luôn
#   fish apps/install-equicord-phoenix.fish --uninstall
#   fish apps/install-equicord-phoenix.fish --phoenix-bin /duong/discord-phoenix
#
# --uninstall chỉ gỡ lib + launcher của script này. Settings/log của
# Equicord trong ~/.local/share/equicord và gói discord-phoenix được
# giữ nguyên; muốn gỡ Phoenix thì tự chạy: sudo pacman -R discord-phoenix

set -g download_url https://github.com/Equicord/Equicord-2/releases/download/devbuild/libequicord.so
set -g equicord_dir $HOME/.local/share/equicord
set -g lib_path $equicord_dir/libequicord.so
set -g info_path $equicord_dir/devbuild-info.txt
set -g desktop_path $HOME/.local/share/applications/discord-phoenix-equicord.desktop
set -g wrapper_path $HOME/.local/bin/discord-phoenix-equicord
set -g phoenix_override ""

set -l dry_run 0
set -l do_check 0
set -l do_uninstall 0
set -l do_launch 0
set -l skip_phoenix 0

while set -q argv[1]
    switch $argv[1]
        case --dry-run
            set dry_run 1
        case --check
            set do_check 1
        case --uninstall
            set do_uninstall 1
        case --launch
            set do_launch 1
        case --skip-phoenix
            set skip_phoenix 1
        case --phoenix-bin
            set -e argv[1]
            if not set -q argv[1]
                echo "--phoenix-bin cần một đường dẫn." >&2
                exit 1
            end
            set -g phoenix_override $argv[1]
        case '--phoenix-bin=*'
            set -g phoenix_override (string replace -- '--phoenix-bin=' '' $argv[1])
        case --help -h
            echo "Usage: fish apps/install-equicord-phoenix.fish [--dry-run] [--check] [--launch] [--uninstall] [--skip-phoenix] [--phoenix-bin PATH]"
            exit 0
        case '*'
            echo "Unknown option: $argv[1] (xem --help)" >&2
            exit 1
    end
    set -e argv[1]
end

# Tìm binary Phoenix: override > PATH > các chỗ gói AUR / installer hay để.
function find_phoenix
    set -l candidates
    if test -n "$phoenix_override"
        set candidates $phoenix_override
    else
        if command -q discord-phoenix
            set candidates $candidates (command -s discord-phoenix)
        end
        set candidates $candidates \
            /opt/discord-phoenix/bin/discord-phoenix \
            /opt/discord-phoenix/usr/bin/discord-phoenix \
            $HOME/.local/bin/discord-phoenix \
            $HOME/.local/share/discord-phoenix/bin/discord-phoenix
    end
    for candidate in $candidates
        if test -x $candidate
            echo $candidate
            return 0
        end
    end
    return 1
end

function aur_helper
    for helper in paru yay
        if command -q $helper
            echo $helper
            return 0
        end
    end
    return 1
end

# --check: chỉ báo cáo, không đổi gì, không cần Arch.
if test $do_check -eq 1
    set -l phoenix_bin (find_phoenix)
    if test -n "$phoenix_bin"
        echo "phoenix: $phoenix_bin"
    else
        echo "phoenix: chưa thấy binary discord-phoenix"
    end
    if command -q pacman
        pacman -Q discord-phoenix 2>/dev/null; or echo "package: chưa cài discord-phoenix (pacman không thấy)"
    end
    if test -f $lib_path
        echo "lib: $lib_path ("(stat -c %s $lib_path)" bytes)"
        if command -q sha256sum
            sha256sum $lib_path
        end
    else
        echo "lib: chưa có $lib_path"
    end
    if test -f $info_path
        echo "--- $info_path"
        cat $info_path
    end
    for launcher in $wrapper_path $desktop_path
        if test -e $launcher
            echo "launcher: $launcher"
        else
            echo "launcher: chưa có $launcher"
        end
    end
    echo "log: $equicord_dir/equicord.log"
    exit 0
end

# --uninstall: gỡ lib + launcher, giữ settings/log và gói Phoenix.
if test $do_uninstall -eq 1
    for target in $lib_path $lib_path.bak $info_path $desktop_path $wrapper_path
        if test $dry_run -eq 1
            echo "[dry-run] rm -f $target"
        else if test -e $target
            rm -f $target
            echo "đã gỡ $target"
        end
    end
    if test $dry_run -eq 0; and command -q update-desktop-database
        update-desktop-database $HOME/.local/share/applications >/dev/null 2>&1; or true
    end
    echo "Settings/log trong $equicord_dir và gói discord-phoenix vẫn giữ nguyên."
    exit 0
end

# Cài thật mới cần Arch/Nyarch; --dry-run chạy đâu cũng được để xem trước.
if test $dry_run -eq 0
    set -l is_arch 0
    if test -f /etc/arch-release
        set is_arch 1
    else if test -f /etc/os-release
        if grep -qiE '^(ID|ID_LIKE)=.*arch' /etc/os-release
            set is_arch 1
        end
    end
    if test $is_arch -eq 0
        echo "Script này chỉ dùng cho Nyarch / Arch-based (cần /etc/arch-release hoặc ID_LIKE chứa arch)." >&2
        echo "Muốn xem trước trên máy khác: --dry-run" >&2
        exit 1
    end
end

# 1. Phoenix phải có trước; Equicord-2 một mình không chạy được.
set -l phoenix_bin (find_phoenix)
if test -z "$phoenix_bin"; and test $skip_phoenix -eq 0
    set -l helper (aur_helper)
    if test -n "$helper"
        if test $dry_run -eq 1
            echo "[dry-run] chưa thấy Phoenix, sẽ chạy: $helper -S --needed discord-phoenix"
            set phoenix_bin /usr/bin/discord-phoenix
        else
            echo "==> Chưa thấy Discord Phoenix, cài gói AUR discord-phoenix bằng $helper"
            $helper -S --needed discord-phoenix; or exit 1
            set phoenix_bin (find_phoenix)
        end
    else
        echo "Chưa thấy Discord Phoenix và không có paru/yay để cài gói AUR discord-phoenix." >&2
        echo "Cài tay rồi chạy lại script:" >&2
        echo "  git clone https://aur.archlinux.org/discord-phoenix.git" >&2
        echo "  cd discord-phoenix && makepkg -si" >&2
        echo "Hoặc chỉ tạo launcher trước: --skip-phoenix" >&2
        exit 1
    end
end
if test -z "$phoenix_bin"
    if test $skip_phoenix -eq 1
        echo "Cảnh báo: --skip-phoenix, launcher sẽ trỏ /usr/bin/discord-phoenix (chưa chắc đã có)." >&2
        set phoenix_bin /usr/bin/discord-phoenix
    else
        echo "Vẫn không tìm thấy binary discord-phoenix sau khi cài. Dừng." >&2
        exit 1
    end
end
echo "Phoenix: $phoenix_bin"

if test $dry_run -eq 1
    echo "[dry-run] curl -fL -o <file tạm trong $equicord_dir> $download_url"
    echo "[dry-run] kiểm tra ELF + dung lượng, giữ bản cũ ở $lib_path.bak, rồi thay $lib_path"
    echo "[dry-run] ghi $info_path (URL, sha256, ngày tải, Phoenix)"
    echo "[dry-run] ghi launcher CLI $wrapper_path"
    echo "[dry-run] ghi launcher desktop $desktop_path"
    echo "[dry-run] Exec=env LD_PRELOAD=$lib_path $phoenix_bin %u"
    exit 0
end

if not command -q curl
    echo "Thiếu curl. Cài trước: sudo pacman -S --needed curl" >&2
    exit 1
end

# 2. Tải vào file tạm cùng thư mục, verify xong mới thay bản cũ.
mkdir -p $equicord_dir $HOME/.local/bin $HOME/.local/share/applications; or exit 1
set -l tmp_lib (mktemp $equicord_dir/.libequicord.so.tmp.XXXXXX); or exit 1
echo "==> Tải libequicord.so (devbuild) từ Equicord/Equicord-2"
if not curl -fL --retry 2 -o $tmp_lib $download_url
    rm -f $tmp_lib
    echo "Tải thất bại, bản cũ (nếu có) còn nguyên. Kiểm tra mạng rồi chạy lại." >&2
    exit 1
end

set -l lib_size (stat -c %s $tmp_lib)
if test $lib_size -lt 500000
    rm -f $tmp_lib
    echo "File tải về chỉ $lib_size bytes, không giống libequicord.so thật. Dừng, bản cũ còn nguyên." >&2
    exit 1
end
if command -q file
    if not file -b $tmp_lib | string match -q '*ELF*'
        rm -f $tmp_lib
        echo "File tải về không phải ELF: "(file -b $tmp_lib) >&2
        echo "Dừng, bản cũ còn nguyên." >&2
        exit 1
    end
end

set -l lib_sha ""
if command -q sha256sum
    set -l sha_parts (sha256sum $tmp_lib | string split ' ')
    set lib_sha $sha_parts[1]
end
if test -f $lib_path
    cp -f $lib_path $lib_path.bak
end
chmod 644 $tmp_lib
mv -f $tmp_lib $lib_path; or exit 1
echo "Đã cài $lib_path ($lib_size bytes, sha256 $lib_sha)"

printf '%s\n' \
    "source: $download_url" \
    "sha256: $lib_sha" \
    "size: $lib_size" \
    "downloaded: "(date -Iseconds) \
    "phoenix: $phoenix_bin" \
    >$info_path

# 3. Launcher CLI + desktop. Phoenix gốc không bị đụng vào.
printf '%s\n' \
    '#!/bin/sh' \
    "# Discord Phoenix + Equicord-2 (devbuild), tạo bởi install-equicord-phoenix.fish" \
    "exec env LD_PRELOAD='$lib_path' '$phoenix_bin' \"\$@\"" \
    >$wrapper_path; or exit 1
chmod 755 $wrapper_path

printf '%s\n' \
    '[Desktop Entry]' \
    'Type=Application' \
    'Name=Discord Phoenix (Equicord)' \
    'GenericName=Internet Messenger' \
    'Comment=Discord Phoenix with the Equicord-2 loader preloaded' \
    "Exec=env LD_PRELOAD=$lib_path $phoenix_bin %u" \
    'Icon=com.discord.libdiscord' \
    'StartupWMClass=com.discord.libdiscord' \
    'Categories=Network;InstantMessaging;' \
    'StartupNotify=true' \
    'Terminal=false' \
    >$desktop_path; or exit 1
chmod 644 $desktop_path

if command -q update-desktop-database
    update-desktop-database $HOME/.local/share/applications >/dev/null 2>&1; or true
end
if not contains $HOME/.local/bin $PATH
    echo "Lưu ý: $HOME/.local/bin chưa có trong PATH, lệnh discord-phoenix-equicord có thể không gọi thẳng được."
end
if command -q pgrep; and pgrep -x discord-phoenix >/dev/null 2>&1
    echo "Lưu ý: Phoenix đang chạy. Đóng hẳn rồi mở lại bằng launcher Equicord thì lib mới mới được nạp."
end

echo "==> Xong. Mở bằng: discord-phoenix-equicord (hoặc icon 'Discord Phoenix (Equicord)')"
echo "    Phoenix gốc không Equicord: discord-phoenix"
echo "    Log loader: $equicord_dir/equicord.log"
echo "    Update Equicord: chạy lại script này. Gỡ: --uninstall"

if test $do_launch -eq 1
    echo "==> Mở Discord Phoenix (Equicord)"
    nohup $wrapper_path >/dev/null 2>&1 &
    disown
end

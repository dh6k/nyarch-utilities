#!/usr/bin/env fish
# install-equicord-phoenix.fish — Equicord-2 (Equicord/Equicord-2) cho
# Discord Phoenix trên Nyarch, đường devbuild: tải libequicord.so build sẵn
# từ release `devbuild` của upstream + tạo launcher, không build từ source.
#
# Đường chính từ 2026-12-24: package `discord` (Stable) sau khi đã bật
# Phoenix trong Settings > Phoenix > Switch to Phoenix. Package đó chỉ là
# bootstrapper; Phoenix thật nằm ở
# ~/.config/discord/phoenix-<version>/bin/discord-phoenix và tự update
# sang folder version mới. Launcher của script này gọi `discord` kèm
# LD_PRELOAD chứ không ghim đường dẫn phoenix-<version>, để Discord tự
# resolve bản hiện tại. Loader chỉ attach khi exe tên `discord-phoenix`
# (hoặc DiscordDevelopment) nên preload qua launcher `discord` thì nó
# nằm im ở process launcher, Phoenix con spawn ra mới nạp. [Unverified:
# launcher của package discord có strip LD_PRELOAD khi spawn Phoenix hay
# không chưa verify trên máy thật — mở lần đầu xong coi equicord.log.]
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
#     Discord gốc được giữ nguyên để fallback: mở `discord` thường là
#     không có Equicord.
#   - Đừng preload chồng Sunbird vào cùng một bản Phoenix [Inference:
#     hai loader cùng hook một process dễ giẫm nhau].
#   - Gói AUR `discord-phoenix` không còn là đường chính và script không
#     tự cài nó nữa. Nếu máy đã có sẵn binary discord-phoenix (AUR /
#     /opt/...) mà package discord chưa có Phoenix, script fallback sang
#     binary đó; `--phoenix-bin` ép một binary cụ thể.
#
# Script này làm gì:
#   1. Detect Phoenix theo thứ tự: --phoenix-bin > package `discord`
#      (lệnh discord + ~/.config/discord/phoenix-*/bin/discord-phoenix)
#      > binary discord-phoenix có sẵn (PATH, /opt/discord-phoenix/...).
#      Chưa có Phoenix thì dừng và in cách bật Phoenix trong settings,
#      không tự cài gì. `--skip-phoenix` bỏ qua detect, launcher vẫn
#      trỏ lệnh `discord`.
#   2. Tải libequicord.so từ release devbuild vào file tạm, kiểm tra là
#      ELF và dung lượng hợp lý, rồi mới thay bản cũ (bản cũ giữ ở
#      libequicord.so.bak). Tải lỗi thì bản cũ còn nguyên.
#   3. Ghi launcher: ~/.local/bin/discord-phoenix-equicord (CLI) và
#      ~/.local/share/applications/discord-phoenix-equicord.desktop.
#      Cả hai đều chạy: env LD_PRELOAD=<lib> <discord|phoenix>
#   4. Ghi ~/.local/share/equicord/devbuild-info.txt (URL, sha256,
#      ngày tải, mode, lệnh launch, Phoenix detect được) để biết đang
#      chạy bản tải lúc nào. Log của loader:
#      ~/.local/share/equicord/equicord.log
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
# Equicord trong ~/.local/share/equicord và package discord /
# discord-phoenix được giữ nguyên.

set -g download_url https://github.com/Equicord/Equicord-2/releases/download/devbuild/libequicord.so
set -g equicord_dir $HOME/.local/share/equicord
set -g lib_path $equicord_dir/libequicord.so
set -g info_path $equicord_dir/devbuild-info.txt
set -g desktop_path $HOME/.local/share/applications/discord-phoenix-equicord.desktop
set -g wrapper_path $HOME/.local/bin/discord-phoenix-equicord
set -g phoenix_override ""

set -g config_home $HOME/.config
if set -q XDG_CONFIG_HOME; and test -n "$XDG_CONFIG_HOME"
    set -g config_home $XDG_CONFIG_HOME
end
set -g discord_config_dir $config_home/discord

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

# Phoenix của package discord: folder phoenix-<version> mới nhất trong
# config dir. Chỉ để detect + báo version, launcher không ghim đường này.
function find_package_phoenix
    set -l candidates
    for candidate in $discord_config_dir/phoenix-*/bin/discord-phoenix $discord_config_dir/phoenix-*/bin/DiscordDevelopment
        if test -x $candidate
            set candidates $candidates $candidate
        end
    end
    if test (count $candidates) -eq 0
        return 1
    end
    printf '%s\n' $candidates | sort -V | tail -n 1
end

# Binary discord-phoenix đứng riêng (AUR / installer cũ), đường fallback.
function find_direct_phoenix
    set -l candidates
    if command -q discord-phoenix
        set candidates $candidates (command -s discord-phoenix)
    end
    set candidates $candidates \
        /opt/discord-phoenix/bin/discord-phoenix \
        /opt/discord-phoenix/usr/bin/discord-phoenix \
        $HOME/.local/bin/discord-phoenix \
        $HOME/.local/share/discord-phoenix/bin/discord-phoenix
    for candidate in $candidates
        if test -x $candidate
            echo $candidate
            return 0
        end
    end
    return 1
end

# distribution trong launcher_settings.toml, nếu file có ghi. File không
# có / không ghi thì không kết luận được Phoenix đang bật hay tắt.
function discord_distribution
    set -l settings $discord_config_dir/launcher_settings.toml
    if not test -f $settings
        return 1
    end
    for line in (cat $settings)
        set -l matched (string match -r '^\s*distribution\s*=\s*"([^"]+)"' -- $line)
        if test (count $matched) -ge 2
            echo $matched[2]
            return 0
        end
    end
    return 1
end

# Detect mode, không đổi gì trên máy:
#   direct          --phoenix-bin hoặc binary discord-phoenix có sẵn
#   discord-package lệnh discord + Phoenix trong ~/.config/discord
#   ""              chưa thấy Phoenix ở đâu
set -g discord_bin ""
if command -q discord
    set -g discord_bin (command -s discord)
end
set -g package_phoenix (find_package_phoenix)
set -g direct_phoenix (find_direct_phoenix)
set -g distribution (discord_distribution)
set -g mode ""
set -g launch_target ""
set -g phoenix_bin ""

if test -n "$phoenix_override"
    set -g mode direct
    set -g launch_target $phoenix_override
    set -g phoenix_bin $phoenix_override
else if test -n "$discord_bin"; and test -n "$package_phoenix"
    set -g mode discord-package
    set -g launch_target $discord_bin
    set -g phoenix_bin $package_phoenix
else if test -n "$direct_phoenix"
    set -g mode direct
    set -g launch_target $direct_phoenix
    set -g phoenix_bin $direct_phoenix
else if test $skip_phoenix -eq 1
    set -g mode discord-package
    if test -n "$discord_bin"
        set -g launch_target $discord_bin
    else
        set -g launch_target /usr/bin/discord
    end
end

# --check: chỉ báo cáo, không đổi gì, không cần Arch.
if test $do_check -eq 1
    if test -n "$mode"
        echo "mode: $mode"
        echo "launch: env LD_PRELOAD=$lib_path $launch_target"
    else
        echo "mode: chưa thấy Phoenix (package discord chưa bật Phoenix, cũng không có binary discord-phoenix)"
    end
    if test -n "$discord_bin"
        echo "discord: $discord_bin"
    else
        echo "discord: chưa thấy lệnh discord trong PATH"
    end
    if command -q pacman
        pacman -Q discord 2>/dev/null; or echo "package: chưa cài discord (pacman không thấy)"
        pacman -Q discord-phoenix 2>/dev/null; or echo "package: chưa cài discord-phoenix (pacman không thấy, không bắt buộc)"
    end
    if test -n "$package_phoenix"
        echo "package phoenix: $package_phoenix"
    else
        echo "package phoenix: chưa thấy $discord_config_dir/phoenix-*/bin/discord-phoenix"
    end
    if test -n "$distribution"
        echo "distribution: $distribution ($discord_config_dir/launcher_settings.toml)"
    else
        echo "distribution: không ghi trong $discord_config_dir/launcher_settings.toml (không kết luận được)"
    end
    if test -n "$direct_phoenix"
        echo "direct phoenix: $direct_phoenix"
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

# --uninstall: gỡ lib + launcher, giữ settings/log và package Discord.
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
    echo "Settings/log trong $equicord_dir và package discord / discord-phoenix vẫn giữ nguyên."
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
if test -n "$phoenix_override"; and not test -x "$phoenix_override"
    echo "--phoenix-bin không executable: $phoenix_override" >&2
    exit 1
end
if test -z "$mode"
    echo "Chưa thấy Discord Phoenix ở đâu cả. Script không tự cài Phoenix nữa." >&2
    if test -n "$discord_bin"
        echo "Package discord đã có ($discord_bin) nhưng chưa thấy $discord_config_dir/phoenix-*/bin/discord-phoenix." >&2
        echo "Mở discord, vào Settings > Phoenix > Switch to Phoenix, đóng hẳn Discord rồi chạy lại script." >&2
    else
        echo "Cài package discord trước: sudo pacman -S --needed discord" >&2
        echo "Rồi mở discord, vào Settings > Phoenix > Switch to Phoenix, đóng hẳn Discord và chạy lại script." >&2
    end
    echo "Hoặc ép một binary Phoenix có sẵn: --phoenix-bin /duong/discord-phoenix" >&2
    echo "Hoặc chỉ tạo launcher trước: --skip-phoenix" >&2
    exit 1
end
echo "Mode: $mode"
echo "Launch: env LD_PRELOAD=$lib_path $launch_target"
if test -n "$phoenix_bin"
    echo "Phoenix detect được: $phoenix_bin"
end
if test "$mode" = discord-package; and test -n "$distribution"; and test "$distribution" != phoenix
    echo "Cảnh báo: launcher_settings.toml ghi distribution = \"$distribution\", không phải \"phoenix\"." >&2
    echo "Mở bằng launcher này Discord sẽ vào client cũ và Equicord không nạp. Bật Phoenix trong Settings > Phoenix trước." >&2
end
if test "$mode" = direct; and test -z "$phoenix_override"; and test -n "$discord_bin"; and test -z "$package_phoenix"
    echo "Lưu ý: package discord chưa có Phoenix nên đang fallback binary discord-phoenix có sẵn."
    echo "Muốn đi đường package discord thì bật Phoenix trong Settings > Phoenix rồi chạy lại script."
end
if test $skip_phoenix -eq 1; and test -z "$package_phoenix"
    echo "Cảnh báo: --skip-phoenix, chưa verify Phoenix trong package discord, launcher vẫn trỏ $launch_target." >&2
end

if test $dry_run -eq 1
    echo "[dry-run] curl -fL -o <file tạm trong $equicord_dir> $download_url"
    echo "[dry-run] kiểm tra ELF + dung lượng, giữ bản cũ ở $lib_path.bak, rồi thay $lib_path"
    echo "[dry-run] ghi $info_path (URL, sha256, ngày tải, mode, launch, Phoenix)"
    echo "[dry-run] ghi launcher CLI $wrapper_path"
    echo "[dry-run] ghi launcher desktop $desktop_path"
    echo "[dry-run] Exec=env LD_PRELOAD=$lib_path $launch_target %u"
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

set -l distribution_record $distribution
if test -z "$distribution_record"
    set distribution_record unknown
end
printf '%s\n' \
    "source: $download_url" \
    "sha256: $lib_sha" \
    "size: $lib_size" \
    "downloaded: "(date -Iseconds) \
    "mode: $mode" \
    "launch: $launch_target" \
    "phoenix: $phoenix_bin" \
    "discord: $discord_bin" \
    "distribution: $distribution_record" \
    >$info_path

# 3. Launcher CLI + desktop. Discord gốc không bị đụng vào.
printf '%s\n' \
    '#!/bin/sh' \
    "# Discord Phoenix + Equicord-2 (devbuild, mode $mode), tạo bởi install-equicord-phoenix.fish" \
    "exec env LD_PRELOAD='$lib_path' '$launch_target' \"\$@\"" \
    >$wrapper_path; or exit 1
chmod 755 $wrapper_path

set -l desktop_icon com.discord.libdiscord
if test "$mode" = discord-package
    set desktop_icon discord
end
printf '%s\n' \
    '[Desktop Entry]' \
    'Type=Application' \
    'Name=Discord Phoenix (Equicord)' \
    'GenericName=Internet Messenger' \
    'Comment=Discord Phoenix with the Equicord-2 loader preloaded' \
    "Exec=env LD_PRELOAD=$lib_path $launch_target %u" \
    "Icon=$desktop_icon" \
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
echo "    Discord gốc không Equicord: $launch_target"
echo "    Log loader: $equicord_dir/equicord.log"
echo "    Update Equicord: chạy lại script này. Gỡ: --uninstall"

if test $do_launch -eq 1
    echo "==> Mở Discord Phoenix (Equicord)"
    nohup $wrapper_path >/dev/null 2>&1 &
    disown
end

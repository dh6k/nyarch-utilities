#!/usr/bin/env fish
# install-ayugram-obs.fish — cài AyuGram Desktop từ OBS repo của maintainer
#
# Bệnh (2026-11-20, Nyarch / Arch, RTX 3050, Wayland):
#   AyuGram bản AUR `ayugram-desktop-bin` 7.0.9-5 là binary đóng gói sẵn,
#   build với `libjxl.so.0.12`. Arch đẩy `libjxl` lên 0.13.0-1 ngày
#   2026-11-20, chỉ còn `libjxl.so.0.13`, nên app chết ngay lúc load:
#     AyuGram: error while loading shared libraries: libjxl.so.0.12:
#     cannot open shared object file: No such file or directory
#   Plasma chỉ báo chung chung: "Launching AyuGram Desktop (Failed) /
#   Could not activate remote peer 'com.ayugram.desktop': unit failed".
#   Tài khoản / tin nhắn không bị gì, chỉ binary không load được.
#
# Cách sửa ở đây: cài bản prebuilt `ayugram-desktop` 7.2.9-3 từ repo OBS
# của chính maintainer AUR (ZhangHua), đã verify 2026-11-20:
#   https://download.opensuse.org/repositories/home:/ZhangHua/Arch/x86_64/
#   ayugram-desktop-7.2.9-3-x86_64.pkg.tar.zst (59 MiB, 20-Nov-2026 11:19)
# Bản này mới hơn bản -bin 7.0.9-5, build với lib hệ thống hiện tại nên
# hết lỗi thiếu libjxl.so.0.12. Không cần build từ source (bản AUR
# `ayugram-desktop` không có hậu tố -bin là bản build từ source, nặng
# và lâu; Chaotic-AUR cũng không cứu được vì nó chỉ có `ayugram-desktop-git`,
# không có bản stable này).
#
# Script này làm gì:
#   0. Chặn ngay nếu không phải Nyarch / Arch-based (không apt, không dnf)
#   1. Thêm repo [home_ZhangHua_Arch] vào /etc/pacman.conf (idempotent,
#      backup timestamp trước khi sửa; append ở CUỐI file để repo chính
#      thức vẫn thắng với các gói trùng tên trong repo này, vd chromium)
#   2. Tải key OBS ra FILE (không nhét vào biến fish — biến fish tách
#      key thành từng dòng, mất dấu xuống dòng là gpg báo "no valid
#      OpenPGP data found"), rồi pacman-key --add + --lsign-key
#   3. Gỡ `ayugram-desktop-bin` cũ nếu còn (xung đột với bản này)
#   4. Cài `sudo pacman -Sy home_ZhangHua_Arch/ayugram-desktop`
#   5. Verify: pacman -Q + ldd /usr/bin/AyuGram không còn "not found"
#      với libjxl
#
# Cách dùng (fish, trên Nyarch):
#   fish apps/install-ayugram-obs.fish
#   fish apps/install-ayugram-obs.fish --dry-run   # chỉ in ra sẽ làm gì, không đổi gì
#   fish apps/install-ayugram-obs.fish --check     # kiểm tra repo / gói / libjxl, không đổi gì
#   fish apps/install-ayugram-obs.fish --uninstall # gỡ gói + gỡ repo khỏi pacman.conf
#   fish apps/install-ayugram-obs.fish --pacman-conf /tmp/pacman.conf  # test với file khác
#
# Chạy lại được bất cứ lúc nào: đã có repo/key/gói rồi thì nó bỏ qua.

set -l repo_name home_ZhangHua_Arch
set -l repo_server 'https://download.opensuse.org/repositories/home:/ZhangHua/Arch/$arch'
set -l key_url 'https://download.opensuse.org/repositories/home:ZhangHua/Arch/x86_64/home_ZhangHua_Arch.key'
set -l key_file /tmp/home_ZhangHua_Arch.key
set -l pacman_conf /etc/pacman.conf
set -l dry_run 0
set -l do_check 0
set -l do_uninstall 0

set -l expect_conf 0
for arg in $argv
    if test $expect_conf -eq 1
        set pacman_conf $arg
        set expect_conf 0
        continue
    end
    switch $arg
        case --dry-run
            set dry_run 1
        case --check
            set do_check 1
        case --uninstall
            set do_uninstall 1
        case --pacman-conf
            set expect_conf 1
        case --help -h
            echo "Usage: fish apps/install-ayugram-obs.fish [--dry-run] [--check] [--uninstall] [--pacman-conf <path>]"
            exit 0
        case '*'
            echo "Unknown option: $arg (xem --help)" >&2
            exit 1
    end
end
if test $expect_conf -eq 1
    echo "--pacman-conf thiếu đường dẫn" >&2
    exit 1
end

# 0. Chỉ Nyarch / Arch-based. Không Debian/Ubuntu (apt), không RHEL/Fedora (dnf/yum).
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
    echo "Không dùng cho Debian/Ubuntu (apt) hay RHEL/Fedora (dnf/yum)." >&2
    exit 1
end

function repo_present
    # $argv[1] = đường dẫn pacman.conf. KHÔNG dùng biến $pacman_conf
    # trực tiếp ở đây: function trong fish không thấy biến `set -l`
    # ở ngoài, biến rỗng sẽ làm grep đọc stdin và treo luôn.
    test -f $argv[1]; and grep -q '^\[home_ZhangHua_Arch\]$' $argv[1]
end

# --check: chỉ báo cáo, không đổi gì
if test $do_check -eq 1
    if repo_present $pacman_conf
        echo "repo: có [$repo_name] trong $pacman_conf"
    else
        echo "repo: chưa có [$repo_name] trong $pacman_conf"
    end
    if pacman -Q ayugram-desktop >/dev/null 2>&1
        pacman -Q ayugram-desktop
    else
        echo "package: chưa cài ayugram-desktop"
    end
    if pacman -Q ayugram-desktop-bin >/dev/null 2>&1
        echo "package: còn bản cũ ayugram-desktop-bin (xung đột):"
        pacman -Q ayugram-desktop-bin
    end
    if test -x /usr/bin/AyuGram
        ldd /usr/bin/AyuGram 2>/dev/null | grep -E 'libjxl|not found'; or echo "ldd: không thấy libjxl / not found"
    else
        echo "binary: chưa có /usr/bin/AyuGram"
    end
    exit 0
end

# --uninstall: gỡ gói + gỡ repo, giữ key trong keyring (vô hại)
if test $do_uninstall -eq 1
    if test $dry_run -eq 1
        echo "[dry-run] sudo pacman -R ayugram-desktop (nếu đã cài)"
        echo "[dry-run] gỡ section [$repo_name] khỏi $pacman_conf (backup timestamp trước)"
        exit 0
    end
    if pacman -Q ayugram-desktop >/dev/null 2>&1
        echo "==> Gỡ ayugram-desktop"
        sudo pacman -R ayugram-desktop; or exit 1
    else
        echo "==> Chưa cài ayugram-desktop, khỏi gỡ gói."
    end
    if repo_present $pacman_conf
        set -l stamp (date +%Y%m%d-%H%M%S)
        echo "==> Backup $pacman_conf -> $pacman_conf.bak.$stamp"
        sudo cp $pacman_conf $pacman_conf.bak.$stamp; or exit 1
        echo "==> Gỡ section [$repo_name] khỏi $pacman_conf"
        sudo sed -i '/^\[home_ZhangHua_Arch\]$/,/^Server = /d' $pacman_conf; or exit 1
        sudo pacman -Sy; or exit 1
    else
        echo "==> Không có repo [$repo_name] trong $pacman_conf."
    end
    echo "==> Xong. Key OBS vẫn nằm trong keyring, không ảnh hưởng gì."
    exit 0
end

# 0. Kiểm tra tool (dry-run cũng cần, vì nó in ra lệnh sẽ chạy)
for cmd in curl gpg awk sudo pacman pacman-key
    if not command -q $cmd
        echo "Thiếu tool: $cmd" >&2
        exit 1
    end
end
if test -f /var/lib/pacman/db.lck
    echo "pacman đang bị lock (/var/lib/pacman/db.lck)." >&2
    echo "Kiểm tra xem có pacman/yay/paru nào đang chạy không: ps aux | grep '[p]acman'" >&2
    echo "Nếu không có tiến trình nào thì gỡ lock tay: sudo rm /var/lib/pacman/db.lck" >&2
    echo "Script KHÔNG tự gỡ lock, vì gỡ nhầm lúc pacman đang chạy sẽ hỏng db." >&2
    exit 1
end

# 1. Thêm repo (idempotent, backup trước)
if repo_present $pacman_conf
    echo "==> Repo [$repo_name] đã có trong $pacman_conf, khỏi thêm."
else
    if test $dry_run -eq 1
        echo "[dry-run] backup $pacman_conf (timestamp) rồi append [$repo_name] + Server = $repo_server"
    else
        set -l stamp (date +%Y%m%d-%H%M%S)
        echo "==> Backup $pacman_conf -> $pacman_conf.bak.$stamp"
        sudo cp $pacman_conf $pacman_conf.bak.$stamp; or exit 1
        echo "==> Thêm repo [$repo_name] vào cuối $pacman_conf"
        printf '\n[home_ZhangHua_Arch]\nServer = https://download.opensuse.org/repositories/home:/ZhangHua/Arch/$arch\n' | sudo tee -a $pacman_conf >/dev/null; or exit 1
    end
end

# 2. Tải key ra FILE rồi import (đừng nhét key vào biến fish)
if test $dry_run -eq 1
    echo "[dry-run] curl -fsSL $key_url -o $key_file"
    echo "[dry-run] sudo pacman-key --init; sudo pacman-key --add $key_file; sudo pacman-key --lsign-key <fingerprint>"
else
    echo "==> Tải key OBS về $key_file"
    curl -fsSL $key_url -o $key_file; or begin
        echo "Không tải được key: $key_url" >&2
        exit 1
    end
    head -n 1 $key_file | grep -q 'BEGIN PGP PUBLIC KEY BLOCK'; or begin
        echo "File tải về không phải key PGP (xem lại $key_file)" >&2
        exit 1
    end
    set -l fingerprint (gpg --quiet --with-colons --import-options show-only --import --fingerprint $key_file | awk -F: '$1 == "fpr" { print $10 }')
    if test -z "$fingerprint"
        echo "Không đọc được fingerprint từ key" >&2
        exit 1
    end
    echo "==> Key fingerprint: $fingerprint"
    if sudo pacman-key --list-keys $fingerprint >/dev/null 2>&1
        echo "==> Key đã có trong keyring, khỏi add/lsign."
    else
        sudo pacman-key --init; or exit 1
        sudo pacman-key --add $key_file; or exit 1
        sudo pacman-key --lsign-key $fingerprint; or exit 1
    end
end

# 3. Gỡ bản -bin cũ nếu còn (xung đột)
if pacman -Q ayugram-desktop-bin >/dev/null 2>&1
    if test $dry_run -eq 1
        echo "[dry-run] sudo pacman -R ayugram-desktop-bin (bản cũ xung đột)"
    else
        echo "==> Gỡ bản cũ ayugram-desktop-bin (xung đột với bản OBS)"
        sudo pacman -R ayugram-desktop-bin; or exit 1
    end
end

# 4. Cài từ repo OBS
if test $dry_run -eq 1
    echo "[dry-run] sudo pacman -Sy $repo_name/ayugram-desktop"
    echo "[dry-run] verify: pacman -Q ayugram-desktop; ldd /usr/bin/AyuGram | grep libjxl"
    exit 0
end
echo "==> Cài ayugram-desktop từ repo $repo_name"
sudo pacman -Sy $repo_name/ayugram-desktop; or exit 1

# 5. Verify
echo "==> Verify:"
pacman -Q ayugram-desktop; or exit 1
ldd /usr/bin/AyuGram 2>/dev/null | grep libjxl; or begin
    echo "ldd không thấy libjxl — kiểm tra lại bằng: ldd /usr/bin/AyuGram | grep 'not found'" >&2
    exit 1
end
if ldd /usr/bin/AyuGram 2>/dev/null | grep -q 'not found'
    echo "Vẫn còn thư viện 'not found':" >&2
    ldd /usr/bin/AyuGram 2>/dev/null | grep 'not found' >&2
    exit 1
end
rm -f $key_file
echo "==> OK: ayugram-desktop đã cài xong. Chạy thử: AyuGram"

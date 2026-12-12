#!/usr/bin/env fish
# install-vsrustium.fish — cài VSRustium / RSCode (rokartur/rscode) như một
# package pacman bình thường, từ PKGBUILD local apps/vsrustium-bin/PKGBUILD.
#
# Vì sao cần PKGBUILD local:
#   - `sudo pacman -S rscode` / `paru -S rscode` đều không có gói nào:
#     repo chính thức không có, AUR cũng không có (kiểm 2026-12-12).
#   - upstream chỉ phát hành tarball Linux (.tar.gz) + AppImage, và bản
#     Linux không tự update trong app.
#   - PKGBUILD này gói đúng tarball release mới nhất (VSRustium 1.148.0.4,
#     2026-12-10, sha256 đã verify) thành .pkg.tar.zst rồi `pacman -U`,
#     nên pacman quản lý nó như package thường: `pacman -Q vsrustium-bin`,
#     `pacman -R vsrustium-bin`, `pacman -Ql vsrustium-bin`.
#   - giới hạn, nói thẳng: `pacman -Syu` KHÔNG tự lên bản mới — muốn update
#     thì bump pkgver + sha256sums trong PKGBUILD rồi build lại (xem mục
#     Update trong README). Giống mọi gói -bin local / AUR khác.
#
# Script này làm gì:
#   0. Chặn ngay nếu không phải Nyarch / Arch-based
#   1. Kiểm tra xung đột với bản cài tay trước đó (/opt/vsrustium,
#      ~/apps/VSRustium-linux-x64, symlink /usr/bin/vsrustium không thuộc
#      về pacman) — pacman từ chối ghi đè file nó không sở hữu, nên phải
#      dọn bản tay trước, script không tự xóa mà chỉ báo đúng lệnh cần chạy
#   2. Cài dependency build: base-devel (makepkg) + dependency runtime
#      của app (webkit2gtk-4.1, gtk3, openssl — theo README upstream)
#   3. Build + cài: makepkg -si trong apps/vsrustium-bin
#   4. Verify: pacman -Q vsrustium-bin + vsrustium --version
#
# Cách dùng (fish, trên Nyarch, từ gốc repo):
#   fish apps/install-vsrustium.fish
#   fish apps/install-vsrustium.fish --dry-run   # chỉ in ra sẽ làm gì, không đổi gì
#   fish apps/install-vsrustium.fish --check     # kiểm tra gói / binary, không đổi gì
#   fish apps/install-vsrustium.fish --uninstall # sudo pacman -R vsrustium-bin

set -l dry_run 0
set -l do_check 0
set -l do_uninstall 0

for arg in $argv
    switch $arg
        case --dry-run
            set dry_run 1
        case --check
            set do_check 1
        case --uninstall
            set do_uninstall 1
        case --help -h
            echo "Usage: fish apps/install-vsrustium.fish [--dry-run] [--check] [--uninstall]"
            exit 0
        case '*'
            echo "Unknown option: $arg (xem --help)" >&2
            exit 1
    end
end

# Thư mục chứa script này = apps/, PKGBUILD ở apps/vsrustium-bin/PKGBUILD.
set -l script_dir (dirname (status --current-filename))
set -l pkgdir_path $script_dir/vsrustium-bin

# 0. Chỉ Nyarch / Arch-based.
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
    exit 1
end

# --check: chỉ báo cáo, không đổi gì
if test $do_check -eq 1
    if pacman -Q vsrustium-bin >/dev/null 2>&1
        pacman -Q vsrustium-bin
    else
        echo "package: chưa cài vsrustium-bin"
    end
    if command -q vsrustium
        vsrustium --version 2>/dev/null; or echo "binary: có vsrustium nhưng --version lỗi"
    else
        echo "binary: chưa có vsrustium trên PATH"
    end
    if test -d /opt/vsrustium
        echo "manual: còn /opt/vsrustium (bản cài tay, xung đột với gói pacman)"
    end
    exit 0
end

# --uninstall: chỉ gỡ gói pacman, không động vào bản cài tay hay ~/.vsrustium
if test $do_uninstall -eq 1
    if test $dry_run -eq 1
        echo "[dry-run] sudo pacman -R vsrustium-bin"
        exit 0
    end
    sudo pacman -R vsrustium-bin; or exit 1
    echo "==> Xong. Settings/extension trong ~/.vsrustium vẫn giữ nguyên."
    exit 0
end

if test $dry_run -eq 1
    echo "[dry-run] kiểm tra xung đột bản cài tay (/opt/vsrustium, /usr/bin/vsrustium không thuộc pacman)"
    echo "[dry-run] sudo pacman -S --needed base-devel webkit2gtk-4.1 gtk3 openssl"
    echo "[dry-run] cd $pkgdir_path && makepkg -si"
    echo "[dry-run] verify: pacman -Q vsrustium-bin; vsrustium --version"
    exit 0
end

for cmd in makepkg sudo pacman
    if not command -q $cmd
        echo "Thiếu tool: $cmd" >&2
        exit 1
    end
end
if not test -f $pkgdir_path/PKGBUILD
    echo "Không thấy PKGBUILD ở $pkgdir_path/PKGBUILD — chạy script từ gốc repo nyarch-utilities." >&2
    exit 1
end
if test -f /var/lib/pacman/db.lck
    echo "pacman đang bị lock (/var/lib/pacman/db.lck)." >&2
    echo "Kiểm tra xem có pacman/yay/paru nào đang chạy không: ps aux | grep '[p]acman'" >&2
    echo "Script KHÔNG tự gỡ lock." >&2
    exit 1
end

# 1. Xung đột với bản cài tay: pacman từ chối ghi đè file nó không sở hữu.
# Không tự xóa — báo đúng lệnh để anh tự dọn, vì /opt/vsrustium là do anh cài.
set -l conflict 0
if test -d /opt/vsrustium
    echo "Xung đột: còn /opt/vsrustium (bản cài tay trước đó)." >&2
    set conflict 1
end
if test -e /usr/bin/vsrustium
    if not pacman -Qo /usr/bin/vsrustium >/dev/null 2>&1
        echo "Xung đột: /usr/bin/vsrustium đã có nhưng không thuộc về gói pacman nào." >&2
        set conflict 1
    end
end
# File .desktop / icon chép tay cũng xung đột y hệt: pacman từ chối ghi
# đè file nó không sở hữu, nên phải dọn luôn (gặp thật 2026-12-12:
# .desktop chép tay vào /usr/share/applications, icon chép tay vào
# hicolor, gói chưa cài mà icon đã trống cả launcher lẫn taskbar).
for f in /usr/share/applications/com.rokartur.vsrustium.desktop /usr/share/icons/hicolor/512x512/apps/vsrustium.png /usr/share/pixmaps/vsrustium.png
    if test -e $f
        if not pacman -Qo $f >/dev/null 2>&1
            echo "Xung đột: $f đã có nhưng không thuộc về gói pacman nào." >&2
            set conflict 1
        end
    end
end
if test $conflict -eq 1
    echo "Dọn bản tay trước rồi chạy lại script:" >&2
    echo "  sudo rm -rf /opt/vsrustium" >&2
    echo "  sudo rm -f /usr/bin/vsrustium /usr/bin/rscode" >&2
    echo "  sudo rm -f /usr/share/applications/com.rokartur.vsrustium.desktop" >&2
    echo "  sudo rm -f /usr/share/icons/hicolor/512x512/apps/vsrustium.png /usr/share/pixmaps/vsrustium.png" >&2
    echo "(settings/extension trong ~/.vsrustium không bị ảnh hưởng.)" >&2
    exit 1
end

# 2. Dependency build + runtime.
echo "==> Cài dependency: base-devel webkit2gtk-4.1 gtk3 openssl"
sudo pacman -S --needed base-devel webkit2gtk-4.1 gtk3 openssl; or exit 1

# 3. Build + cài từ PKGBUILD local.
echo "==> Build + cài từ $pkgdir_path/PKGBUILD"
cd $pkgdir_path; or exit 1
makepkg -si; or exit 1

# 4. Verify.
echo "==> Verify:"
pacman -Q vsrustium-bin; or exit 1
vsrustium --version; or exit 1
echo "==> OK: vsrustium-bin đã cài như package thường. Chạy thử: vsrustium"

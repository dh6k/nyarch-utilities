#!/usr/bin/env fish
# install-pacman-pkg.fish — thêm "Install Package with Pacman" vào menu chuột phải của Dolphin (KDE Plasma)
# Bản fish, tương đương install-pacman-pkg.sh, cho Nyarch (shell mặc định là fish).
#
# Làm gì: ghi install-pacman-pkg.desktop vào cả 2 chỗ Dolphin đọc service menu:
#   ~/.local/share/kio/servicemenus
#   ~/.local/share/kservices5/ServiceMenus
# Sau đó chuột phải file .pkg.tar.zst / .pkg.tar.xz -> "Install Package with Pacman"
# sẽ mở konsole và chạy sudo pacman -U <file>.
#
# Cách dùng (fish, trên Nyarch):
#   fish system/install-pacman-pkg.fish
#   ./install-pacman-pkg.fish   # nhờ shebang, cần chmod +x trước
#
# Chạy lại được bất cứ lúc nào, ghi đè file cũ giống hệt nhau.

for dir in ~/.local/share/kio/servicemenus ~/.local/share/kservices5/ServiceMenus
    mkdir -p "$dir"
    printf '%s\n' \
        '[Desktop Entry]' \
        'Type=Service' \
        'MimeType=application/x-zstd-compressed-tar;application/x-xz-compressed-tar;' \
        'Actions=installPackage' \
        '' \
        '[Desktop Action installPackage]' \
        'Name=Install Package with Pacman' \
        'Icon=utilities-terminal' \
        'Exec=konsole --hold -e sudo pacman -U %F' \
        > "$dir/install-pacman-pkg.desktop"
    chmod +x "$dir/install-pacman-pkg.desktop"
end

echo "==> OK: install-pacman-pkg.desktop đã ghi vào kio/servicemenus và kservices5/ServiceMenus."

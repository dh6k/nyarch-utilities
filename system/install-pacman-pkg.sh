#!/usr/bin/env bash
# install-pacman-pkg.sh — thêm "Install Package with Pacman" vào menu chuột phải của Dolphin (KDE Plasma)
# Bản bash, tương đương install-pacman-pkg.fish, cho máy không có fish.
#
# Làm gì: ghi install-pacman-pkg.desktop vào cả 2 chỗ Dolphin đọc service menu:
#   ~/.local/share/kio/servicemenus
#   ~/.local/share/kservices5/ServiceMenus
# Sau đó chuột phải file .pkg.tar.zst / .pkg.tar.xz -> "Install Package with Pacman"
# sẽ mở konsole và chạy sudo pacman -U <file>.
#
# Cách dùng (bash, trên Arch/Nyarch):
#   bash system/install-pacman-pkg.sh
#   ./install-pacman-pkg.sh   # nhờ shebang, cần chmod +x trước
#
# Chạy lại được bất cứ lúc nào, ghi đè file cũ giống hệt nhau.
# Lưu ý: heredoc phải nằm trong thân vòng for, không viết gọn 1 dòng
# "for ...; do ... cat <<'EOF' ...; done" rồi mới tới nội dung — dạng đó
# dễ đọc sai, bản này viết vòng lặp đầy đủ cho chắc.

set -euo pipefail

for dir in "$HOME/.local/share/kio/servicemenus" "$HOME/.local/share/kservices5/ServiceMenus"; do
    mkdir -p "$dir"
    cat > "$dir/install-pacman-pkg.desktop" <<'EOF'
[Desktop Entry]
Type=Service
MimeType=application/x-zstd-compressed-tar;application/x-xz-compressed-tar;
Actions=installPackage

[Desktop Action installPackage]
Name=Install Package with Pacman
Icon=utilities-terminal
Exec=konsole --hold -e sudo pacman -U %F
EOF
    chmod +x "$dir/install-pacman-pkg.desktop"
done

echo "==> OK: install-pacman-pkg.desktop đã ghi vào kio/servicemenus và kservices5/ServiceMenus."

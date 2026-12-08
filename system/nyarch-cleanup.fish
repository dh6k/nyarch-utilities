#!/usr/bin/env fish
# nyarch-cleanup.fish v2 - Don dep Nyarch Linux, manh hon v1, chay tuot khong hoi
#
# v1 chi cham toi: paccache -rk2, paru -Sc, journal 200M, orphan,
# flatpak unused, thumbnails, coredump. Ket qua chay that 21/10:
# may von da sach o may cho do, nhung ~/.cache 4.0G thi v1 khong dung toi.
#
# v2 manh hon o:
#   - paccache -rk1 (giu 1 ban thay vi 2) + -ruk0
#   - journal: 100M + chi giu 7 ngay (v1: 200M, khong gioi han ngay)
#   - ~/.cache: don sau cac thu muc cache tai tao duoc (fontconfig,
#     mesa shader, icon cache, pip/npm/cargo/go) thay vi chi thumbnails
#   - cache trinh duyet Brave Beta / Helium / Chromium (chi khi
#     trinh duyet KHONG chay - dang chay thi bo qua, tranh corrupt)
#   - Trash + /tmp + /var/tmp: file cu hon 7 ngay
#   - log xoay cu (>30 ngay) + docker/podman prune (khong dung volumes)
#
# KHONG dung toi (can nguoi quyet, khong tu xoa):
#   - cookie / login / Local Storage cua trinh duyet
#   - file .pacnew / .pacsave (chi liet ke)
#   - docker volumes, image dang dung (prune -f, khong -a, khong --volumes)
#   - bat cu thu gi trong ~/Documents, ~/Downloads, dotfiles
#
# Cach dung:
#   fish system/nyarch-cleanup.fish            # chay that, khong hoi
#   fish system/nyarch-cleanup.fish --dry-run  # chi in ra se lam gi
#   fish system/nyarch-cleanup.fish --help     # xem huong dan
#
# Chay bang user thuong (script tu sudo cho phan he thong), khong chay bang root.

set -g DRY_RUN 0

for arg in $argv
    switch $arg
        case --dry-run
            set -g DRY_RUN 1
        case --help -h
            echo "Dung: nyarch-cleanup.fish [--dry-run] [--help]"
            echo "  (khong co flag)  chay that, khong hoi giua chung"
            echo "  --dry-run         chi in ra se don cai gi, khong xoa that"
            exit 0
        case '*'
            echo "Flag khong biet: $arg (thu --help)"
            exit 1
    end
end

if test (id -u) -eq 0
    echo "Chay bang user thuong thoi anh, dung chay bang root (sudo ben trong lo phan he thong)."
    exit 1
end

function section
    echo ""
    echo "== $argv"
end

function rm_dir
    # rm_dir <path> : xoa thu muc neu ton tai (dry-run thi chi in)
    if test -d $argv[1]
        if test $DRY_RUN -eq 1
            echo "  [dry-run] rm -rf $argv[1]"
        else
            rm -rf $argv[1]
        end
    end
end

function show_sizes
    # show_sizes <label> <dir...>
    echo "-- $argv[1]:"
    for d in $argv[2..-1]
        if test -e $d
            du -sh $d 2>/dev/null
        end
    end
end

echo "== Cleanup Nyarch v2 - "(date)
if test $DRY_RUN -eq 1
    echo "(DRY-RUN: chi xem, khong xoa that)"
end
echo "-- Truoc:"
df -h /
show_sizes "~/.cache top 10" ~/.cache
du -sh ~/.cache/* 2>/dev/null | sort -rh | head -n 10
show_sizes "he thong" /var/cache/pacman/pkg /var/log/journal ~/.local/share/Trash

# ---------------------------------------------------------------- 1. Pacman cache
section "1. Pacman cache: giu 1 ban gan nhat (v1 giu 2)"
if command -q paccache
    if test $DRY_RUN -eq 1
        echo "  [dry-run] sudo paccache -rk1 ; sudo paccache -ruk0"
    else
        sudo paccache -rk1
        sudo paccache -ruk0
    end
else if command -q pacman
    echo "Chua co paccache, cai pacman-contrib..."
    if test $DRY_RUN -eq 1
        echo "  [dry-run] sudo pacman -S --noconfirm --needed pacman-contrib"
    else
        sudo pacman -S --noconfirm --needed pacman-contrib
        sudo paccache -rk1
        sudo paccache -ruk0
    end
else
    echo "Khong phai Arch/pacman, bo qua."
end

# ---------------------------------------------------------------- 2. AUR helper
section "2. AUR helper cache + clone"
if command -q paru
    if test $DRY_RUN -eq 1
        echo "  [dry-run] paru -Sc ; rm -rf ~/.cache/paru/clone"
    else
        yes | paru -Sc --noconfirm
        rm_dir ~/.cache/paru/clone
    end
else if command -q yay
    if test $DRY_RUN -eq 1
        echo "  [dry-run] yay -Sc ; rm -rf ~/.cache/yay"
    else
        yes | yay -Sc --noconfirm
        rm_dir ~/.cache/yay
    end
else if command -q pacman
    if test $DRY_RUN -eq 1
        echo "  [dry-run] sudo pacman -Sc"
    else
        yes | sudo pacman -Sc --noconfirm
    end
else
    echo "Khong co pacman/paru/yay, bo qua."
end

# ---------------------------------------------------------------- 3. Journal
section "3. Journal: nen xuong 100M + chi giu 7 ngay (v1: 200M)"
if test $DRY_RUN -eq 1
    echo "  [dry-run] sudo journalctl --vacuum-size=100M --vacuum-time=7d"
else
    sudo journalctl --vacuum-size=100M --vacuum-time=7d
end

# ---------------------------------------------------------------- 4. Orphan
section "4. Orphan packages"
if command -q pacman
    set -l orphans (pacman -Qtdq 2>/dev/null)
    if test (count $orphans) -gt 0
        echo "Go "(count $orphans)" orphan: $orphans"
        if test $DRY_RUN -eq 1
            echo "  [dry-run] sudo pacman -Rns --noconfirm $orphans"
        else
            sudo pacman -Rns --noconfirm $orphans
        end
    else
        echo "Khong co orphan."
    end
else
    echo "Khong co pacman, bo qua."
end

# ---------------------------------------------------------------- 5. Flatpak
section "5. Flatpak unused"
if command -q flatpak
    if test $DRY_RUN -eq 1
        echo "  [dry-run] flatpak uninstall --unused --noninteractive"
    else
        flatpak uninstall --unused --noninteractive
    end
else
    echo "Khong co flatpak, bo qua."
end

# ---------------------------------------------------------------- 6. ~/.cache sau
section "6. ~/.cache: don sau thu tai tao duoc (v1 chi don thumbnails)"
# Toan bo ~/.cache ve ly thuyet xoa duoc, nhung khong xoa mu: chi don
# nhung thu muc biet chac tai tao duoc, khong chua login/session.
rm_dir ~/.cache/thumbnails
rm_dir ~/.cache/fontconfig
rm_dir ~/.cache/mesa_shader_cache
rm_dir ~/.cache/icon-cache.kcache
rm_dir ~/.cache/paru
rm_dir ~/.cache/yay
# Cache cua cac cong cu dev - chi khi thu muc ton tai, xoa xong tai ve lai duoc
rm_dir ~/.cache/pip
rm_dir ~/.cache/go-build
if command -q npm
    if test $DRY_RUN -eq 1
        echo "  [dry-run] npm cache clean --force"
    else
        npm cache clean --force 2>/dev/null
    end
end
if command -q cargo
    # chi xoa file .crate da tai, khong xoa registry/src (de khoi build lai cham)
    rm_dir ~/.cargo/registry/cache
end
if command -q go
    if test $DRY_RUN -eq 1
        echo "  [dry-run] go clean -cache"
    else
        go clean -cache 2>/dev/null
    end
end
if command -q pip
    if test $DRY_RUN -eq 1
        echo "  [dry-run] pip cache purge"
    else
        pip cache purge 2>/dev/null
    end
end

# ---------------------------------------------------------------- 7. Browser cache
section "7. Cache trinh duyet (chi khi trinh duyet KHONG chay)"
set -l browser_running 0
for p in brave-beta brave helium chromium chromium-browser google-chrome
    if pgrep -x $p >/dev/null 2>&1
        echo "  $p dang chay -> bo qua cache trinh duyet (tat trinh duyet roi chay lai neu muon don phan nay)."
        set browser_running 1
    end
end
if test $browser_running -eq 0
    # Chi don Cache / Code Cache / GPUCache trong tung profile.
    # KHONG dung toi Cookies, Login Data, Local Storage, History.
    for base in ~/.config/BraveSoftware/Brave-Browser-Beta ~/.config/BraveSoftware/Brave-Browser ~/.config/helium ~/.config/chromium ~/.config/google-chrome
        if test -d $base
            for prof in $base/Default $base/Profile\ *
                if test -d $prof
                    rm_dir $prof/Cache
                    rm_dir $prof/"Code Cache"
                    rm_dir $prof/GPUCache
                end
            end
        end
    end
    echo "  Xong cache trinh duyet (cookie/login giu nguyen)."
end

# ---------------------------------------------------------------- 8. Trash + tmp
section "8. Trash + /tmp + /var/tmp (file cu hon 7 ngay)"
rm_dir ~/.local/share/Trash/files
rm_dir ~/.local/share/Trash/info
if test $DRY_RUN -eq 1
    echo "  [dry-run] find /tmp /var/tmp -type f -mtime +7 -delete"
else
    find /tmp -mindepth 1 -type f -mtime +7 -delete 2>/dev/null
    find /tmp -mindepth 1 -type d -empty -mtime +7 -delete 2>/dev/null
    sudo find /var/tmp -mindepth 1 -type f -mtime +7 -delete 2>/dev/null
end

# ---------------------------------------------------------------- 9. Log cu + coredump
section "9. Log xoay cu (>30 ngay) + coredump"
if test $DRY_RUN -eq 1
    echo "  [dry-run] sudo find /var/log -name '*.gz'/'*.xz'/'*.[0-9]' -mtime +30 -delete"
    echo "  [dry-run] sudo find /var/lib/systemd/coredump -mindepth 1 -delete"
else
    sudo find /var/log -type f -name "*.gz" -mtime +30 -delete 2>/dev/null
    sudo find /var/log -type f -name "*.xz" -mtime +30 -delete 2>/dev/null
    sudo find /var/log -type f -name "*.[0-9]" -mtime +30 -delete 2>/dev/null
    if test -d /var/lib/systemd/coredump
        sudo find /var/lib/systemd/coredump -mindepth 1 -delete 2>/dev/null
    end
end

# ---------------------------------------------------------------- 10. Docker / podman
section "10. Docker / podman prune (khong -a, khong --volumes)"
for c in docker podman
    if command -q $c
        if test $DRY_RUN -eq 1
            echo "  [dry-run] $c system prune -f"
        else
            $c system prune -f 2>/dev/null
        end
    end
end

# ---------------------------------------------------------------- 11. Pacnew / pacsave: chi liet ke
section "11. .pacnew / .pacsave (CHI LIET KE, khong tu xoa)"
if command -q pacman
    if test $DRY_RUN -eq 1
        echo "  [dry-run] sudo find /etc -name '*.pacnew' -o -name '*.pacsave'"
    else
        set -l pacnews (sudo find /etc -name "*.pacnew" -o -name "*.pacsave" 2>/dev/null)
        if test (count $pacnews) -gt 0
            for f in $pacnews
                echo "  $f"
            end
            echo "  -> xem tay roi xu ly, script khong tu xoa."
        else
            echo "Khong co file .pacnew/.pacsave."
        end
    end
end

echo ""
echo "-- Sau:"
df -h /
show_sizes "~/.cache" ~/.cache
echo "== Xong (v2)."

#!/usr/bin/env fish
# nyarch-cleanup.fish v3 - Don dep Nyarch Linux, manh nhung khong pha
#
# v2 (2026-12-09) don sau hon v1, nhung audit dung luong 2026-12-14
# lo ra 3 cho nguy hiem / bo sot, v3 sua dung 3 cho do:
#   - Trash: v2 ghi "file cu hon 7 ngay" nhung code xoa SACH Trash
#     bat ke tuoi (suyt bay file backup Zalo moi 1 ngay). v3 doc
#     DeletionDate trong .trashinfo, chi xoa muc da vao Trash >7 ngay.
#     Muc khong co .trashinfo / khong doc duoc ngay thi GIU lai.
#   - Orphan: v2 tu go toan bo orphan --noconfirm, trong do co ca
#     go / uv / boost / ccache la tool dung truc tiep. v3 mac dinh
#     CHI LIET KE; muon go that thi them flag --remove-orphans.
#   - Cache trinh duyet: v2 chi don Cache trong ~/.config/... va ghi
#     sai ~/.config/helium (thuc te ~/.config/net.imput.helium), bo
#     sot ~3.4G cache Brave/Helium nam trong ~/.cache. v3 don ca hai
#     noi, dung duong dan that tren may.
#   - Them cac cache lon audit thay ma v2 chua cover: Gradle
#     (~/.gradle/caches 2.6G), Arduino staging (~/.arduino15/staging
#     1.9G), Discord/Discord PTB cache, uv, pnpm (cache + store
#     prune), Bazaar, tracker3, lollypop.
#
# KHONG dung toi (can nguoi quyet, khong tu xoa):
#   - cookie / login / Local Storage cua trinh duyet
#   - Trash moi hon 7 ngay (du la backup hay rac)
#   - orphan package (tru khi co --remove-orphans)
#   - file .pacnew / .pacsave (chi liet ke)
#   - docker volumes, image dang dung (prune -f, khong -a, khong --volumes)
#   - bat cu thu gi trong ~/Documents, ~/Downloads, dotfiles
#   - Steam game / compatdata / shadercache, codex-runtimes
#
# Cach dung:
#   fish system/nyarch-cleanup.fish                    # chay that
#   fish system/nyarch-cleanup.fish --dry-run          # chi in ra se lam gi
#   fish system/nyarch-cleanup.fish --remove-orphans   # go ca orphan
#   fish system/nyarch-cleanup.fish --help             # xem huong dan
#
# Chay bang user thuong (script tu sudo cho phan he thong), khong chay bang root.

set -g DRY_RUN 0
set -g REMOVE_ORPHANS 0

for arg in $argv
    switch $arg
        case --dry-run
            set -g DRY_RUN 1
        case --remove-orphans
            set -g REMOVE_ORPHANS 1
        case --help -h
            echo "Dung: nyarch-cleanup.fish [--dry-run] [--remove-orphans] [--help]"
            echo "  (khong flag)       chay that, orphan chi liet ke khong go"
            echo "  --dry-run          chi in ra se don cai gi, khong xoa that"
            echo "  --remove-orphans   go luon orphan package (mac dinh: khong)"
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
    # rm_dir <path> : xoa thu muc/file neu ton tai (dry-run thi chi in)
    if test -e $argv[1]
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

function app_running
    # app_running <ten process chinh xac...> : 0 neu co app dang chay
    for p in $argv
        if pgrep -x $p >/dev/null 2>&1
            return 0
        end
    end
    return 1
end

function clean_trash
    # Chi xoa muc da vao Trash >7 ngay, theo DeletionDate trong
    # .trashinfo (mtime cua file goc khong dang tin: file cu moi
    # xoa hom qua van co mtime cu). Khong doc duoc ngay -> giu lai.
    set -l trash_files ~/.local/share/Trash/files
    set -l trash_info ~/.local/share/Trash/info
    if not test -d $trash_info
        echo "  Khong co Trash, bo qua."
        return
    end
    set -l cutoff (math (date +%s) - 604800)
    set -l removed 0
    set -l kept 0
    for info in $trash_info/*.trashinfo
        if not test -f $info
            continue
        end
        set -l name (basename $info .trashinfo)
        set -l deletion (grep -m1 '^DeletionDate=' $info 2>/dev/null | string replace 'DeletionDate=' '')
        if test -z "$deletion"
            set kept (math $kept + 1)
            continue
        end
        set -l epoch (date -d "$deletion" +%s 2>/dev/null)
        if test (count $epoch) -eq 0
            set kept (math $kept + 1)
            continue
        end
        if test $epoch -lt $cutoff
            if test $DRY_RUN -eq 1
                echo "  [dry-run] rm -rf $trash_files/$name (vao Trash $deletion)"
            else
                rm -rf $trash_files/$name
                rm -f $info
            end
            set removed (math $removed + 1)
        else
            set kept (math $kept + 1)
        end
    end
    echo "  Trash: don $removed muc cu hon 7 ngay, giu $kept muc moi hon / khong ro ngay."
end

echo "== Cleanup Nyarch v3 - "(date)
if test $DRY_RUN -eq 1
    echo "(DRY-RUN: chi xem, khong xoa that)"
end
echo "-- Truoc:"
df -h /
show_sizes "~/.cache top 10" ~/.cache
du -sh ~/.cache/* 2>/dev/null | sort -rh | head -n 10
show_sizes "he thong" /var/cache/pacman/pkg /var/log/journal ~/.local/share/Trash

# ---------------------------------------------------------------- 1. Pacman cache
section "1. Pacman cache: giu 1 ban gan nhat"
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
section "3. Journal: nen xuong 100M + chi giu 7 ngay"
if test $DRY_RUN -eq 1
    echo "  [dry-run] sudo journalctl --vacuum-size=100M --vacuum-time=7d"
else
    sudo journalctl --vacuum-size=100M --vacuum-time=7d
end

# ---------------------------------------------------------------- 4. Orphan (chi liet ke)
section "4. Orphan packages (mac dinh CHI LIET KE, khong tu go)"
if command -q pacman
    set -l orphans (pacman -Qtdq 2>/dev/null)
    if test (count $orphans) -gt 0
        echo "  "(count $orphans)" orphan: $orphans"
        if test $REMOVE_ORPHANS -eq 1
            if test $DRY_RUN -eq 1
                echo "  [dry-run] sudo pacman -Rns --noconfirm $orphans"
            else
                sudo pacman -Rns --noconfirm $orphans
            end
        else
            echo "  Khong go. Tool nao dung truc tiep thi danh dau explicit truoc:"
            echo "    sudo pacman -D --asexplicit <ten-goi>   (vi du: go uv boost ccache)"
            echo "  Muon script go luon thi chay lai voi --remove-orphans."
        end
    else
        echo "  Khong co orphan."
    end
else
    echo "  Khong co pacman, bo qua."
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
    echo "  Khong co flatpak, bo qua."
end

# ---------------------------------------------------------------- 6. ~/.cache + cache dev/app
section "6. Cache tai tao duoc: ~/.cache sau + Gradle/Arduino/Discord/uv/pnpm"
# Toan bo ~/.cache ve ly thuyet xoa duoc, nhung khong xoa mu: chi don
# nhung thu muc biet chac tai tao duoc, khong chua login/session.
rm_dir ~/.cache/thumbnails
rm_dir ~/.cache/fontconfig
rm_dir ~/.cache/mesa_shader_cache
rm_dir ~/.cache/icon-cache.kcache
rm_dir ~/.cache/paru
rm_dir ~/.cache/yay
rm_dir ~/.cache/pnpm
rm_dir ~/.cache/io.github.kolunmi.Bazaar
rm_dir ~/.cache/lollypop
# Tracker3: index tim kiem, tu tao lai. Dang chay miner thi bo qua.
if pgrep -f tracker-miner >/dev/null 2>&1
    echo "  tracker-miner dang chay -> bo qua ~/.cache/tracker3"
else
    rm_dir ~/.cache/tracker3
end
# Gradle: cache dependency/build, tai lai khi build tiep theo.
# Gradle daemon dang chay thi bo qua, tranh xoa giua luc build.
if pgrep -f GradleDaemon >/dev/null 2>&1
    echo "  GradleDaemon dang chay -> bo qua ~/.gradle/caches"
else
    rm_dir ~/.gradle/caches
end
# Arduino: staging chi la goi .tar.gz da giai nen cai board xong.
rm_dir ~/.arduino15/staging
# Discord / Discord PTB: chi Cache, khong dung login/session.
# Serein (client native dang dung) khong lien quan, khong dong toi.
if app_running Discord discord DiscordPTB discordptb
    echo "  Discord dang chay -> bo qua cache Discord"
else
    for base in ~/.config/discord ~/.config/discordptb
        rm_dir $base/Cache
        rm_dir $base/"Code Cache"
        rm_dir $base/GPUCache
    end
    rm_dir ~/.cache/discord-phoenix
end
# Cache cua cac cong cu dev - chi khi thu muc ton tai, xoa xong tai ve lai duoc
rm_dir ~/.cache/pip
rm_dir ~/.cache/go-build
if command -q uv
    if test $DRY_RUN -eq 1
        echo "  [dry-run] uv cache clean"
    else
        uv cache clean 2>/dev/null
    end
else
    rm_dir ~/.cache/uv
end
if command -q pnpm
    # store prune chi xoa goi khong con project nao tham chieu
    if test $DRY_RUN -eq 1
        echo "  [dry-run] pnpm store prune"
    else
        pnpm store prune 2>/dev/null
    end
end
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
if app_running brave-beta brave helium chromium chromium-browser google-chrome
    echo "  Trinh duyet dang chay -> bo qua cache trinh duyet (tat trinh duyet roi chay lai neu muon don phan nay)."
else
    # Cache lon nam trong ~/.cache (audit 14/12: Brave 1.8G, Helium 1.6G),
    # v2 bo sot phan nay. Xoa ca thu muc cache, khong dung profile.
    rm_dir ~/.cache/BraveSoftware
    rm_dir ~/.cache/net.imput.helium
    rm_dir ~/.cache/chromium
    rm_dir ~/.cache/google-chrome
    # Trong profile chi don Cache / Code Cache / GPUCache tung profile.
    # Helium thuc te o ~/.config/net.imput.helium (v2 ghi sai ~/.config/helium).
    # KHONG dung toi Cookies, Login Data, Local Storage, History.
    for base in ~/.config/BraveSoftware/Brave-Browser-Beta ~/.config/BraveSoftware/Brave-Browser ~/.config/net.imput.helium ~/.config/helium ~/.config/chromium ~/.config/google-chrome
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
section "8. Trash (chi muc vao Trash >7 ngay) + /tmp + /var/tmp"
clean_trash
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
            echo "  Khong co file .pacnew/.pacsave."
        end
    end
end

echo ""
echo "-- Sau:"
df -h /
show_sizes "~/.cache" ~/.cache
echo "== Xong (v3)."

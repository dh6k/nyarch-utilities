#!/usr/bin/env fish
# setup-cloudflare-warp.fish — Cloudflare WARP client (team 1b1a6) + lối ra Amsterdam qua Box 2
#
# Bối cảnh:
#   Box 2 (Nodaroo, Amsterdam) chạy microsocks SOCKS5 ở 172.18.3.1:1080,
#   thoát ra internet bằng IP 185.244.1.66 (Amsterdam).
#   Tunnel box2 (named, dh6k.vip) đã có private network route 172.18.0.0/16
#   (thêm bằng `cloudflared tunnel route ip add` trên box).
#   WARP client enroll vào team 1b1a6 thì máy chạm thẳng được dải
#   172.18.0.0/16 qua tunnel, không cần chạy `cloudflared access tcp`
#   cho từng dịch vụ nữa.
#
# Lưu ý:
#   - WARP trơn (không qua box) thoát ra edge Cloudflare gần VN, KHÔNG
#     phải Amsterdam. Lối ra Amsterdam chỉ có khi traffic đi qua SOCKS5
#     trên box (172.18.3.1:1080).
#   - Box không NAT được (thiếu CAP_NET_ADMIN) nên không route 0.0.0.0/0
#     qua box; muốn cả máy đi qua Amsterdam thì dùng SOCKS5 theo từng
#     app, không phải bật WARP là xong.
#   - Nếu chỉ muốn traffic tới box đi qua WARP (còn lại đi đường thường),
#     đặt Split Tunnels ở dashboard Zero Trust: Settings -> WARP Client
#     -> Device settings -> Split Tunnels -> Include, chỉ thêm 172.18.0.0/16.
#   - NetworkManager mà quản lý interface CloudflareWARP thì nó tự gỡ
#     route 172.18.0.0/16 mà warp-svc cài vào (đã thấy route giật liên
#     hồi trong log 00:46, `ip route` trống trơn dù rule fwmark của WARP
#     có tồn tại). Script ghi file conf để NM bỏ qua interface này.
#
# Cách dùng (fish, trên Nyarch):
#   fish system/setup-cloudflare-warp.fish            # cài + đăng ký + nối + test
#   fish system/setup-cloudflare-warp.fish --dry-run  # chỉ in ra sẽ làm gì
#   fish system/setup-cloudflare-warp.fish --check    # kiểm tra trạng thái hiện tại
#   fish system/setup-cloudflare-warp.fish --team 1b1a6
#
# Bước đăng ký cần mở trình duyệt để authorize thiết bị: script in link,
# anh mở link, đăng nhập Cloudflare, authorize, rồi quay lại terminal
# Enter để script chạy tiếp.

set -l team "1b1a6"
set -l box_socks "172.18.3.1:1080"
set -l expect_ip "185.244.1.66"
set -l proxy_user ""
set -l dry_run 0
set -l check_only 0

set -l i 1
while test $i -le (count $argv)
    set -l arg $argv[$i]
    switch $arg
        case --team
            set i (math $i + 1)
            if test $i -gt (count $argv)
                echo "Thiếu giá trị cho --team" >&2
                exit 1
            end
            set team $argv[$i]
        case --proxy-user
            set i (math $i + 1)
            if test $i -gt (count $argv)
                echo "Thiếu giá trị cho --proxy-user (dạng user:pass)" >&2
                exit 1
            end
            set proxy_user $argv[$i]
        case --dry-run
            set dry_run 1
        case --check
            set check_only 1
        case --help -h
            echo "Usage: fish system/setup-cloudflare-warp.fish [--team <name>] [--proxy-user <user:pass>] [--dry-run] [--check]"
            echo "  --team       Zero Trust team (mặc định: 1b1a6)"
            echo "  --proxy-user user:pass của SOCKS5 trên box (proxy đã bật auth từ 2026-12-05; không đưa thì bước test sẽ bỏ qua)"
            echo "  --dry-run    chỉ in ra sẽ làm gì, không chạm gì"
            echo "  --check      kiểm tra WARP + lối ra Amsterdam hiện tại"
            exit 0
        case '--*'
            echo "Flag không biết: $arg (xem --help)" >&2
            exit 1
        case '*'
            echo "Thừa đối số: $arg (xem --help)" >&2
            exit 1
    end
    set i (math $i + 1)
end

function test_exit
    echo "==> Test lối ra Amsterdam qua SOCKS5 $box_socks ..."
    if not command -q curl
        echo "Thiếu curl, không test được." >&2
        return 1
    end
    if test -z "$proxy_user"
        echo "    (Proxy đã bật user/pass auth, chạy với --proxy-user user:pass để test. Bỏ qua bước test.)"
        return 0
    end
    set -l got (curl -s --max-time 15 --socks5-hostname $box_socks --proxy-user $proxy_user https://api.ipify.org 2>/dev/null)
    if test -z "$got"
        echo "FAIL: không nối được tới SOCKS5 $box_socks (WARP đã nối chưa? route 172.18.0.0/16 đã thêm chưa?)" >&2
        echo "Đường khác không cần WARP: cloudflared access tcp --hostname proxy.dh6k.vip --listener 127.0.0.1:1080, rồi SOCKS5 127.0.0.1:1080." >&2
        return 1
    end
    echo "    IP thoát ra: $got"
    if test "$got" = "$expect_ip"
        echo "==> OK: đúng Amsterdam ($expect_ip)."
        return 0
    else
        echo "Cảnh báo: IP thoát ra khác $expect_ip (đổi IP box hoặc proxy không qua box)." >&2
        return 1
    end
end

if test $check_only -eq 1
    warp-cli status; or echo "warp-cli chưa chạy / chưa cài." >&2
    test_exit
    exit $status
end

if test $dry_run -eq 1
    echo "==> (dry-run) Cài cloudflare-warp qua yay/paru nếu chưa có warp-cli"
    echo "==> (dry-run) sudo systemctl enable --now warp-svc"
    echo "==> (dry-run) Ghi /etc/NetworkManager/conf.d/cloudflare-warp.conf để NM bỏ qua interface CloudflareWARP + reload NM"
    echo "==> (dry-run) warp-cli registration new $team  (mở link authorize trong trình duyệt)"
    echo "==> (dry-run) warp-cli connect"
    echo "==> (dry-run) Test: curl --socks5-hostname $box_socks --proxy-user <user:pass> https://api.ipify.org (mong đợi $expect_ip; proxy đã bật auth, không có --proxy-user thì bỏ qua test)"
    exit 0
end

# 1. Cài cloudflare-warp
if command -q warp-cli
    echo "==> warp-cli đã có, bỏ qua bước cài."
else
    echo "==> Cài cloudflare-warp ..."
    if command -q yay
        yay -S --noconfirm cloudflare-warp; or begin
            echo "yay cài lỗi." >&2
            exit 1
        end
    else if command -q paru
        paru -S --noconfirm cloudflare-warp; or begin
            echo "paru cài lỗi." >&2
            exit 1
        end
    else
        echo "Không thấy yay/paru. Cài 1 cái rồi chạy lại script này." >&2
        exit 1
    end
end

# 2. Bật warp-svc
echo "==> Bật warp-svc ..."
sudo systemctl enable --now warp-svc; or begin
    echo "Không bật được warp-svc." >&2
    exit 1
end

# 2b. Bảo NetworkManager đừng quản lý interface CloudflareWARP.
#     NM mà quản lý cái tun này thì nó tự gỡ route 172.18.0.0/16 mà
#     warp-svc cài vào (đã thấy route giật liên hồi trong log 00:46,
#     `ip route` trống trơn dù rule fwmark của WARP có tồn tại).
#     Ghi file conf bền vững + set unmanaged ngay lập tức.
echo "==> Bảo NetworkManager bỏ qua interface CloudflareWARP ..."
printf '[keyfile]\nunmanaged-devices=interface-name:CloudflareWARP\n' | sudo tee /etc/NetworkManager/conf.d/cloudflare-warp.conf > /dev/null; or begin
    echo "Không ghi được file conf NetworkManager." >&2
    exit 1
end
sudo systemctl reload NetworkManager; or echo "    (reload NetworkManager lỗi, cứ tiếp tục.)"
nmcli device set CloudflareWARP managed no 2>/dev/null
echo "    (Nếu máy chưa nối WARP thì lệnh nmcli trên báo lỗi, cứ bỏ qua.)"

# 3. Đăng ký vào team (cần authorize trong trình duyệt).
#    Máy đã đăng ký rồi thì lệnh này lỗi, cứ bỏ qua, bước test sẽ nói thật.
echo "==> Đăng ký thiết bị vào team $team ..."
echo "    Một link authorize sẽ hiện ra dưới đây."
warp-cli registration new $team
if test $status -ne 0
    echo "    (Đăng ký báo lỗi — có thể máy đã đăng ký team rồi, bỏ qua.)"
end
read -P "Mở link authorize vừa hiện (nếu có), đăng nhập + authorize xong rồi Enter để tiếp tục... " -l _dummy

# 4. Nối WARP
echo "==> Nối WARP ..."
warp-cli connect; or begin
    echo "warp-cli connect lỗi." >&2
    exit 1
end
sleep 5
warp-cli status

# 5. Test lối ra Amsterdam
test_exit; or exit 1

echo "==> Xong. Từ giờ trỏ app về SOCKS5 $box_socks (không username/pass)"
echo "    mà không cần chạy `cloudflared access tcp` nữa, miễn là WARP đang nối."
echo "    Ngắt WARP: warp-cli disconnect"

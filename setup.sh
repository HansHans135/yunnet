: <<'::CMD'
@echo off
echo Opening admin PowerShell window...
powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-NoExit','-Command','irm https://yn.hans0805.me/ps1 | iex'"
exit
::CMD
# ↑ 上面是給 Windows cmd 用的（curl ... | cmd），bash 會當成 heredoc 略過
# yunnet - 雲科網路固定 IP 快速設定 (macOS / Linux)
# 用法: curl -fsSL https://yn.hans0805.me | bash        (macOS / Linux)
#       curl -fsSL https://yn.hans0805.me | cmd         (Windows cmd)

PREFIX="140.125"
MASK="255.255.255.0"
CIDR="24"
DNS1="140.125.252.1"
DNS2="140.125.253.2"

TTY=/dev/tty
if [ ! -r "$TTY" ]; then
  echo "錯誤：需要在互動式終端機中執行" >&2
  exit 1
fi

die() { printf '\033[31m錯誤：%s\033[0m\n' "$*" >"$TTY"; exit 1; }
say() { printf '%s\n' "$*" >"$TTY"; }

SCRIPT_URL="https://yn.hans0805.me/sh"
if [ "$(id -u)" -ne 0 ]; then
  command -v sudo >/dev/null 2>&1 || die "需要 root 權限，請切換成 root 後再執行"
  say "需要系統管理員權限，請輸入密碼..."
  if [ -f "${BASH_SOURCE[0]:-}" ]; then
    exec sudo bash "${BASH_SOURCE[0]}" <"$TTY"
  fi
  exec sudo bash -c "curl -fsSL '$SCRIPT_URL' | bash" <"$TTY"
fi

OS="$(uname -s)"

# ---------- 收集網卡清單 ----------
# 陣列: NAMES(顯示用) DEVS(裝置名) MACS SERVICES(macOS 網路服務名)
NAMES=(); DEVS=(); MACS=(); SERVICES=()

if [ "$OS" = "Darwin" ]; then
  svc=""
  while IFS= read -r line; do
    case "$line" in
      "("[0-9]*")"*)
        svc="${line#*) }" ;;
      "(Hardware Port:"*)
        dev="$(printf '%s' "$line" | sed -n 's/.*Device: \([^)]*\)).*/\1/p')"
        [ -z "$dev" ] && continue
        mac="$(ifconfig "$dev" 2>/dev/null | awk '/ether /{print $2; exit}')"
        [ -z "$mac" ] && mac="--"
        svc_clean="${svc#\*}"   # 停用的服務前面會有 *
        NAMES+=("$svc_clean ($dev)"); DEVS+=("$dev"); MACS+=("$mac"); SERVICES+=("$svc_clean")
        ;;
    esac
  done < <(networksetup -listnetworkserviceorder)
elif [ "$OS" = "Linux" ]; then
  for p in /sys/class/net/*; do
    dev="${p##*/}"
    [ "$dev" = "lo" ] && continue
    [ -e "$p/device" ] || case "$dev" in en*|eth*|wl*) ;; *) continue ;; esac
    mac="$(cat "$p/address" 2>/dev/null)"
    state="$(cat "$p/operstate" 2>/dev/null)"
    NAMES+=("$dev [$state]"); DEVS+=("$dev"); MACS+=("${mac:---}"); SERVICES+=("")
  done
else
  die "不支援的系統：$OS（Windows 請使用 setup.ps1）"
fi

COUNT=${#DEVS[@]}
[ "$COUNT" -gt 0 ] || die "找不到任何網卡"

# ---------- 上下鍵選單 ----------
SEL=0
draw_menu() {
  local i
  for ((i = 0; i < COUNT; i++)); do
    if [ "$i" -eq "$SEL" ]; then
      printf '\033[2K\033[7m > %-32s %s \033[0m\n' "${NAMES[$i]}" "${MACS[$i]}" >"$TTY"
    else
      printf '\033[2K   %-32s %s\n' "${NAMES[$i]}" "${MACS[$i]}" >"$TTY"
    fi
  done
}

say ""
say "請用 ↑/↓ 選擇網卡，Enter 確認："
say ""
printf '\033[?25l' >"$TTY"            # 隱藏游標
trap 'printf "\033[?25h" >"$TTY"' EXIT
draw_menu
while true; do
  IFS= read -rsn1 key <"$TTY"
  if [ "$key" = $'\x1b' ]; then
    IFS= read -rsn2 -t 1 rest <"$TTY"
    case "$rest" in
      "[A"|"OA") SEL=$(( (SEL - 1 + COUNT) % COUNT )) ;;
      "[B"|"OB") SEL=$(( (SEL + 1) % COUNT )) ;;
    esac
  elif [ "$key" = "k" ]; then SEL=$(( (SEL - 1 + COUNT) % COUNT ))
  elif [ "$key" = "j" ]; then SEL=$(( (SEL + 1) % COUNT ))
  elif [ -z "$key" ]; then break
  fi
  printf '\033[%dA' "$COUNT" >"$TTY"
  draw_menu
done
printf '\033[?25h' >"$TTY"

DEV="${DEVS[$SEL]}"
SERVICE="${SERVICES[$SEL]}"
say ""
say "已選擇：${NAMES[$SEL]}  ${MACS[$SEL]}"

# ---------- 輸入 IP ----------
valid_octet() { [[ "$1" =~ ^[0-9]{1,3}$ ]] && [ "$1" -ge "$2" ] && [ "$1" -le "$3" ]; }

while true; do
  printf '請輸入 IP 後兩段 %s.' "$PREFIX" >"$TTY"
  IFS= read -r tail <"$TTY"
  tail="$(printf '%s' "$tail" | tr -d '[:space:]')"
  a="${tail%%.*}"; b="${tail#*.}"
  if [ "$a" != "$tail" ] && valid_octet "$a" 0 255 && valid_octet "$b" 1 253; then
    a=$((10#$a)); b=$((10#$b))
    break
  fi
  say "格式錯誤，請輸入像 12.34 這樣的格式（第四段 1-253）"
done

IP="$PREFIX.$a.$b"
GW="$PREFIX.$a.254"

say ""
say "  網卡    : $DEV"
say "  IP      : $IP/$CIDR ($MASK)"
say "  Gateway : $GW"
say "  DNS     : $DNS1, $DNS2"
printf '確定要套用嗎？[Y/n] ' >"$TTY"
IFS= read -r ans <"$TTY"
case "$ans" in n|N|no|NO) say "已取消"; exit 0 ;; esac

# ---------- 套用 ----------
if [ "$OS" = "Darwin" ]; then
  networksetup -setmanual "$SERVICE" "$IP" "$MASK" "$GW" || die "設定 IP 失敗"
  networksetup -setdnsservers "$SERVICE" "$DNS1" "$DNS2" || die "設定 DNS 失敗"

elif command -v nmcli >/dev/null 2>&1 && nmcli -t general status >/dev/null 2>&1; then
  CON="$(nmcli -g GENERAL.CONNECTION device show "$DEV" 2>/dev/null)"
  if [ -z "$CON" ] || [ "$CON" = "--" ]; then
    CON="$(nmcli -t -f NAME,DEVICE connection show | awk -F: -v d="$DEV" '$2==d{print $1; exit}')"
  fi
  if [ -z "$CON" ]; then
    CON="yunnet-$DEV"
    nmcli connection add type ethernet ifname "$DEV" con-name "$CON" >/dev/null || die "建立連線失敗"
  fi
  nmcli connection modify "$CON" \
    ipv4.method manual \
    ipv4.addresses "$IP/$CIDR" \
    ipv4.gateway "$GW" \
    ipv4.dns "$DNS1 $DNS2" \
    ipv4.ignore-auto-dns yes || die "NetworkManager 設定失敗"
  nmcli connection up "$CON" >/dev/null || die "啟用連線失敗"

elif command -v netplan >/dev/null 2>&1 && [ -d /etc/netplan ]; then
  F=/etc/netplan/99-yunnet-$DEV.yaml
  cat >"$F" <<EOF
network:
  version: 2
  ethernets:
    $DEV:
      dhcp4: false
      addresses: [$IP/$CIDR]
      routes:
        - to: default
          via: $GW
      nameservers:
        addresses: [$DNS1, $DNS2]
EOF
  chmod 600 "$F"
  netplan apply || die "netplan apply 失敗（設定檔：$F）"

else
  say "找不到 NetworkManager / netplan，改用 ip 指令（重開機後會失效）"
  ip addr flush dev "$DEV"
  ip addr add "$IP/$CIDR" dev "$DEV" || die "設定 IP 失敗"
  ip link set "$DEV" up
  ip route replace default via "$GW" dev "$DEV" || die "設定 Gateway 失敗"
  printf 'nameserver %s\nnameserver %s\n' "$DNS1" "$DNS2" >/etc/resolv.conf
fi

printf '\033[32m完成！%s 已設定為 %s\033[0m\n' "$DEV" "$IP" >"$TTY"

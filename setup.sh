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

# ---------- 樣式 ----------
R=$'\033[0m'; B=$'\033[1m'; D=$'\033[2m'
RED=$'\033[31m'; GRN=$'\033[32m'; YEL=$'\033[33m'; CYN=$'\033[36m'; GRY=$'\033[90m'
CLR=$'\033[2K'; UP=$'\033[1A'

out()  { printf '%b' "$*" >"$TTY"; }
say()  { printf '%s\n' "$*" >"$TTY"; }
die()  { out "\n  ${RED}${B}✘${R} ${RED}$*${R}\n\n"; exit 1; }
ok()   { out "  ${GRN}✔${R} ${D}$1${R}  ${B}$2${R}\n"; }
warn() { out "  ${YEL}!${R} $*\n"; }
step() { out "\n  ${CYN}${B}步驟 $1${R}${GRY}/3${R}  ${B}$2${R}\n  ${GRY}──────────────────────────────────────${R}\n"; }
clear_up() { local n=$1; while [ "$n" -gt 0 ]; do out "${UP}\r${CLR}"; n=$((n - 1)); done; }

SCRIPT_URL="https://yn.hans0805.me/sh"
if [ "$(id -u)" -ne 0 ]; then
  command -v sudo >/dev/null 2>&1 || die "需要 root 權限，請切換成 root 後再執行"
  out "\n  ${YEL}需要系統管理員權限，請輸入電腦密碼${R}\n\n"
  if [ -f "${BASH_SOURCE[0]:-}" ]; then
    exec sudo bash "${BASH_SOURCE[0]}" <"$TTY"
  fi
  exec sudo bash -c "curl -fsSL '$SCRIPT_URL' | bash" <"$TTY"
fi

OS="$(uname -s)"

# ---------- 標題 ----------
out '\033[2J\033[H'
out "\n"
out "  ${CYN}${B}╭─────────────────────────────╮${R}\n"
out "  ${CYN}${B}│${R}   ${B}Y U N N E T${R}               ${CYN}${B}│${R}\n"
out "  ${CYN}${B}│${R}   ${GRY}YunTech Static IP Setup${R}   ${CYN}${B}│${R}\n"
out "  ${CYN}${B}╰─────────────────────────────╯${R}\n"
out "  ${GRY}雲科網路固定 IP 快速設定${R}\n"

# ---------- 收集網卡清單 ----------
# 陣列: NAMES(顯示用) DEVS(裝置名) MACS UPS(是否連線) SERVICES(macOS 網路服務名)
NAMES=(); DEVS=(); MACS=(); UPS=(); SERVICES=()

if [ "$OS" = "Darwin" ]; then
  svc=""
  while IFS= read -r line; do
    case "$line" in
      "("[0-9]*")"*)
        svc="${line#*) }" ;;
      "(Hardware Port:"*)
        dev="$(printf '%s' "$line" | sed -n 's/.*Device: \([^)]*\)).*/\1/p')"
        [ -z "$dev" ] && continue
        info="$(ifconfig "$dev" 2>/dev/null)"
        mac="$(printf '%s\n' "$info" | awk '/ether /{print $2; exit}')"
        up=0; printf '%s' "$info" | grep -q 'status: active' && up=1
        svc_clean="${svc#\*}"   # 停用的服務前面會有 *
        NAMES+=("$svc_clean ($dev)"); DEVS+=("$dev"); MACS+=("${mac:---}"); UPS+=("$up"); SERVICES+=("$svc_clean")
        ;;
    esac
  done < <(networksetup -listnetworkserviceorder)
elif [ "$OS" = "Linux" ]; then
  for p in /sys/class/net/*; do
    dev="${p##*/}"
    [ "$dev" = "lo" ] && continue
    [ -e "$p/device" ] || case "$dev" in en*|eth*|wl*) ;; *) continue ;; esac
    mac="$(cat "$p/address" 2>/dev/null)"
    up=0; [ "$(cat "$p/operstate" 2>/dev/null)" = "up" ] && up=1
    NAMES+=("$dev"); DEVS+=("$dev"); MACS+=("${mac:---}"); UPS+=("$up"); SERVICES+=("")
  done
else
  die "不支援的系統：$OS"
fi

COUNT=${#DEVS[@]}
[ "$COUNT" -gt 0 ] || die "找不到任何網卡"

# ---------- 步驟 1：選擇網卡 ----------
step 1 "選擇網卡"
out "  ${GRY}↑/↓ 移動   Enter 確認${R}\n\n"

SEL=0
draw_menu() {
  local i dot
  for ((i = 0; i < COUNT; i++)); do
    if [ "${UPS[$i]}" = 1 ]; then dot="${GRN}●${R}"; else dot="${GRY}○${R}"; fi
    if [ "$i" -eq "$SEL" ]; then
      out "${CLR}  ${CYN}${B}❯${R} ${dot} ${CYN}${MACS[$i]}${R}   ${B}${NAMES[$i]}${R}\n"
    else
      out "${CLR}    ${dot} ${GRY}${MACS[$i]}   ${NAMES[$i]}${R}\n"
    fi
  done
  out "\n${CLR}  ${GRY}${GRN}●${GRY} 已連線   ○ 未連線${R}\n"
}
MENU_LINES=$((COUNT + 2))

out '\033[?25l'
trap 'out "\033[?25h"' EXIT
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
  out "\033[${MENU_LINES}A"
  draw_menu
done
out '\033[?25h'

DEV="${DEVS[$SEL]}"
SERVICE="${SERVICES[$SEL]}"
clear_up $((MENU_LINES + 4))
ok "網卡" "${NAMES[$SEL]}  ${GRY}${MACS[$SEL]}${R}"

# ---------- 步驟 2：輸入 IP ----------
step 2 "輸入 IP"
out "  ${GRY}輸入後兩段，例如 12.34${R}\n\n"

valid_octet() { [[ "$1" =~ ^[0-9]{1,3}$ ]] && [ "$1" -ge "$2" ] && [ "$1" -le "$3" ]; }

# 逐字輸入：第三段滿 3 位數自動補「.」，只接受數字、「.」、退格、Enter
read_ip() {
  local c rest
  IPBUF=""
  while true; do
    out "\r${CLR}  ${CYN}${B}❯${R} ${B}${PREFIX}.${R}${CYN}${IPBUF}${R}"
    IFS= read -rsn1 c <"$TTY"
    case "$c" in
      "") out "\n"; return ;;
      [0-9])
        if [[ "$IPBUF" == *.* ]]; then
          rest="${IPBUF##*.}"
          [ ${#rest} -lt 3 ] && IPBUF="$IPBUF$c"
        elif [ ${#IPBUF} -ge 3 ]; then
          IPBUF="$IPBUF.$c"
        else
          IPBUF="$IPBUF$c"
          [ ${#IPBUF} -eq 3 ] && IPBUF="$IPBUF."
        fi ;;
      .) [[ "$IPBUF" != *.* ]] && [ -n "$IPBUF" ] && IPBUF="$IPBUF." ;;
      $'\x7f'|$'\b') IPBUF="${IPBUF%?}" ;;
      $'\x1b') IFS= read -rsn2 -t 1 rest <"$TTY" ;;   # 忽略方向鍵等
    esac
  done
}

ERR=0
while true; do
  read_ip
  tail="$IPBUF"
  a="${tail%%.*}"; b="${tail#*.}"
  if [ "$a" != "$tail" ] && valid_octet "$a" 0 255 && valid_octet "$b" 1 253; then
    a=$((10#$a)); b=$((10#$b))
    break
  fi
  clear_up $((1 + ERR))
  out "  ${RED}✘ 「${tail}」格式不對，請輸入像 12.34（第三段 0-255、第四段 1-253）${R}\n"
  ERR=1
done

IP="$PREFIX.$a.$b"
GW="$PREFIX.$a.254"
[[ "$IP" =~ ^140\.125\.[0-9]{1,3}\.[0-9]{1,3}$ ]] || die "IP 格式異常：$IP"
clear_up $((6 + ERR))
ok "IP  " "$IP"

# ---------- 步驟 3：確認 ----------
step 3 "確認設定"
out "\n"
out "    ${GRY}網卡${R}       ${B}$DEV${R}\n"
out "    ${GRY}IP${R}         ${B}${CYN}$IP${R}${GRY}/$CIDR${R}\n"
out "    ${GRY}遮罩${R}       $MASK\n"
out "    ${GRY}Gateway${R}    $GW\n"
out "    ${GRY}DNS${R}        $DNS1\n"
out "               $DNS2\n"
out "\n"
out "  ${B}套用設定？${R} ${GRY}[Y/n]${R} "
IFS= read -r ans <"$TTY"
case "$ans" in n|N|no|NO) out "\n  ${GRY}已取消，沒有變更任何設定${R}\n\n"; exit 0 ;; esac

out "\n  ${CYN}⋯${R} 正在套用設定...\n"

# ---------- 套用 ----------
if [ "$OS" = "Darwin" ]; then
  METHOD="networksetup"
  networksetup -setmanual "$SERVICE" "$IP" "$MASK" "$GW" || die "設定 IP 失敗"
  networksetup -setdnsservers "$SERVICE" "$DNS1" "$DNS2" || die "設定 DNS 失敗"

elif command -v nmcli >/dev/null 2>&1 && nmcli -t general status >/dev/null 2>&1; then
  METHOD="NetworkManager"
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
  METHOD="netplan"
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
  netplan apply >/dev/null 2>&1 || die "netplan apply 失敗（設定檔：$F）"

else
  METHOD="ip 指令，重開機後會失效"
  ip addr flush dev "$DEV"
  ip addr add "$IP/$CIDR" dev "$DEV" || die "設定 IP 失敗"
  ip link set "$DEV" up
  ip route replace default via "$GW" dev "$DEV" || die "設定 Gateway 失敗"
  printf 'nameserver %s\nnameserver %s\n' "$DNS1" "$DNS2" >/etc/resolv.conf
fi

# ---------- 結果 ----------
clear_up 1
ok "套用" "${GRY}($METHOD)${R}"

if [ "$OS" = "Darwin" ]; then PING="ping -c 1 -t 2"; else PING="ping -c 1 -W 2"; fi
sleep 1
if $PING "$GW" >/dev/null 2>&1; then
  ok "連線" "Gateway $GW 回應正常"
else
  warn "${YEL}Gateway $GW 沒有回應，請確認網路線或 IP 是否正確${R}"
fi

out "\n  ${GRN}${B}完成！${R} ${B}$DEV${R} 已設定為 ${CYN}${B}$IP${R}\n\n"

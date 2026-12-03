# yunnet - 雲科網路固定 IP 快速設定 (Windows)
# 用法（PowerShell）: irm https://yn.hans0805.me | iex
#      （cmd）      : curl -fsSL https://yn.hans0805.me | cmd

$ScriptUrl = 'https://yn.hans0805.me/ps1'
$Prefix = '140.125'
$Mask   = '255.255.255.0'
$Dns1   = '140.125.252.1'
$Dns2   = '140.125.253.2'

try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

# ---------- 樣式 ----------
function W($text, $color = 'Gray', [switch]$n) {
    if ($n) { Write-Host $text -ForegroundColor $color -NoNewline }
    else    { Write-Host $text -ForegroundColor $color }
}
function Ok($label, $value, $extra = '') {
    W '  √ ' Green -n; W "$label  " DarkGray -n; W $value White -n
    if ($extra) { W "  $extra" DarkGray } else { W '' }
}
function Step($num, $title) {
    W ''
    W "  步驟 $num" Cyan -n; W '/3' DarkGray -n; W "  $title" White
    W '  ──────────────────────────────────────' DarkGray
}
function Fail($msg) { W ''; W "  × $msg" Red; W '' }
# 清除從 $row 到目前游標之間的所有行，並把游標移回 $row
function ClearFrom($row) {
    $now = [Console]::CursorTop
    $w = [Console]::WindowWidth - 1
    for ($r = $row; $r -le $now; $r++) {
        [Console]::SetCursorPosition(0, $r); [Console]::Write(' ' * $w)
    }
    [Console]::SetCursorPosition(0, $row)
}

# ---------- 需要系統管理員權限，否則自動提權重跑 ----------
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
           ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    W ''; W '  需要系統管理員權限，請在跳出的視窗中按「是」' Yellow; W ''
    Start-Process powershell -Verb RunAs -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-NoExit',
        '-Command', "irm $ScriptUrl | iex")
    return
}

# ---------- 標題 ----------
Clear-Host
W ''
W '  ┌─────────────────────────────┐' Cyan
W '  │' Cyan -n; W '   Y U N N E T               ' White -n; W '│' Cyan
W '  │' Cyan -n; W '   YunTech Static IP Setup   ' DarkGray -n; W '│' Cyan
W '  └─────────────────────────────┘' Cyan
W '  雲科網路固定 IP 快速設定' DarkGray

# ---------- 網卡清單 ----------
$adapters = @(Get-NetAdapter | Where-Object { $_.MacAddress } | Sort-Object @{e={$_.Status -ne 'Up'}}, Name)
if ($adapters.Count -eq 0) { Fail '找不到任何網卡'; return }

# ---------- 步驟 1：選擇網卡 ----------
$stepTop = [Console]::CursorTop
Step 1 '選擇網卡'
W '  ↑/↓ 移動   Enter 確認' DarkGray
W ''

$sel = 0
$menuTop = [Console]::CursorTop
[Console]::CursorVisible = $false
while ($true) {
    [Console]::SetCursorPosition(0, $menuTop)
    $w = [Console]::WindowWidth - 1
    for ($i = 0; $i -lt $adapters.Count; $i++) {
        $a = $adapters[$i]
        [Console]::Write(' ' * $w); [Console]::SetCursorPosition(0, $menuTop + $i)
        $up = $a.Status -eq 'Up'
        $mac = $a.MacAddress -replace '-', ':'
        if ($i -eq $sel) {
            W '  ＞ ' Cyan -n
            if ($up) { W '● ' Green -n } else { W '○ ' DarkGray -n }
            W "$mac   " Cyan -n; W $a.Name White -n; W "  $($a.InterfaceDescription)" DarkGray
        } else {
            W '     ' -n
            if ($up) { W '● ' Green -n } else { W '○ ' DarkGray -n }
            W "$mac   $($a.Name)" DarkGray
        }
    }
    W ''
    W '  ● ' Green -n; W '已連線   ○ 未連線' DarkGray
    $k = [Console]::ReadKey($true)
    if     ($k.Key -eq 'UpArrow')   { $sel = ($sel - 1 + $adapters.Count) % $adapters.Count }
    elseif ($k.Key -eq 'DownArrow') { $sel = ($sel + 1) % $adapters.Count }
    elseif ($k.Key -eq 'Enter')     { break }
}
[Console]::CursorVisible = $true

$nic = $adapters[$sel]
$nicMac = $nic.MacAddress -replace '-', ':'
ClearFrom ($stepTop + 1)
Ok '網卡' $nic.Name $nicMac

# ---------- 步驟 2：輸入 IP ----------
$stepTop = [Console]::CursorTop
Step 2 '輸入 IP'
W '  輸入後兩段，例如 12.34' DarkGray
W ''
# 逐字輸入：第三段滿 3 位數自動補「.」，只接受數字、「.」、退格、Enter
function Read-IpTail {
    $buf = ''
    $row = [Console]::CursorTop
    while ($true) {
        [Console]::SetCursorPosition(0, $row)
        W '  ＞ ' Cyan -n; W "$Prefix." White -n; W $buf Cyan -n
        $col = [Console]::CursorLeft
        [Console]::Write(' ' * 8); [Console]::SetCursorPosition($col, $row)
        $k = [Console]::ReadKey($true)
        $ch = $k.KeyChar
        if ($k.Key -eq 'Enter') { W ''; return $buf }
        elseif ($k.Key -eq 'Backspace') { if ($buf.Length -gt 0) { $buf = $buf.Substring(0, $buf.Length - 1) } }
        elseif ($ch -match '^[0-9]$') {
            if ($buf.Contains('.')) {
                if ($buf.Split('.')[1].Length -lt 3) { $buf += $ch }
            } elseif ($buf.Length -ge 3) {
                $buf += ".$ch"
            } else {
                $buf += $ch
                if ($buf.Length -eq 3) { $buf += '.' }
            }
        }
        elseif ($ch -eq '.') { if ($buf.Length -gt 0 -and -not $buf.Contains('.')) { $buf += '.' } }
    }
}

$inputTop = [Console]::CursorTop
while ($true) {
    $tail = Read-IpTail
    if ($tail -match '^(\d{1,3})\.(\d{1,3})$') {
        $c = [int]$Matches[1]; $d = [int]$Matches[2]
        if ($c -le 255 -and $d -ge 1 -and $d -le 253) { break }
    }
    ClearFrom $inputTop
    W "  × 「$tail」格式不對，請輸入像 12.34（第三段 0-255、第四段 1-253）" Red
}

$ip = "$Prefix.$c.$d"
$gw = "$Prefix.$c.254"
ClearFrom ($stepTop + 1)
Ok 'IP  ' $ip

# ---------- 步驟 3：確認 ----------
Step 3 '確認設定'
W ''
W '    網卡       ' DarkGray -n; W $nic.Name White
W '    IP         ' DarkGray -n; W $ip Cyan -n; W '/24' DarkGray
W '    遮罩       ' DarkGray -n; W $Mask
W '    Gateway    ' DarkGray -n; W $gw
W '    DNS        ' DarkGray -n; W $Dns1
W "               $Dns2"
W ''
W '  套用設定？ ' White -n; W '[Y/n] ' DarkGray -n
$ans = [Console]::ReadLine() + ''
if ($ans.Trim() -match '^(n|no)$') { W ''; W '  已取消，沒有變更任何設定' DarkGray; W ''; return }

W ''
$applyTop = [Console]::CursorTop
W '  … ' Cyan -n; W '正在套用設定...'

# ---------- 套用 ----------
$name = $nic.Name
$o1 = netsh interface ipv4 set address name="$name" source=static address=$ip mask=$Mask gateway=$gw 2>&1
if ($LASTEXITCODE -ne 0) { ClearFrom $applyTop; Fail "設定 IP 失敗：$($o1 -join ' ')"; return }
$o2 = netsh interface ipv4 set dnsservers name="$name" source=static address=$Dns1 register=primary validate=no 2>&1
$o3 = netsh interface ipv4 add dnsservers name="$name" address=$Dns2 index=2 validate=no 2>&1
if ($LASTEXITCODE -ne 0) { ClearFrom $applyTop; Fail "設定 DNS 失敗：$($o3 -join ' ')"; return }

ClearFrom $applyTop
Ok '套用' 'netsh' ''

# ---------- 連線測試 ----------
Start-Sleep -Seconds 2
if (Test-Connection -ComputerName $gw -Count 1 -Quiet -ErrorAction SilentlyContinue) {
    Ok '連線' "Gateway $gw 回應正常"
} else {
    W '  ! ' Yellow -n; W "Gateway $gw 沒有回應，請確認網路線或 IP 是否正確" Yellow
}

W ''
W '  完成！ ' Green -n; W $name White -n; W ' 已設定為 ' -n; W $ip Cyan
W ''

# yunnet - 雲科網路固定 IP 快速設定 (Windows)
# 用法（PowerShell）: irm https://raw.githubusercontent.com/HansHans135/yunnet/main/setup.ps1 | iex

$ScriptUrl = 'https://raw.githubusercontent.com/HansHans135/yunnet/main/setup.ps1'
$Prefix = '140.125'
$Mask   = '255.255.255.0'
$Dns1   = '140.125.252.1'
$Dns2   = '140.125.253.2'

try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

# ---------- 需要系統管理員權限，否則自動提權重跑 ----------
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
           ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host '需要系統管理員權限，正在要求提權...' -ForegroundColor Yellow
    Start-Process powershell -Verb RunAs -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-NoExit',
        '-Command', "irm $ScriptUrl | iex")
    return
}

# ---------- 網卡清單 ----------
$adapters = @(Get-NetAdapter | Where-Object { $_.MacAddress } | Sort-Object Name)
if ($adapters.Count -eq 0) { Write-Host '找不到任何網卡' -ForegroundColor Red; return }

# ---------- 上下鍵選單 ----------
$sel = 0
Write-Host ''
Write-Host '請用 ↑/↓ 選擇網卡，Enter 確認：'
Write-Host ''
$top = [Console]::CursorTop
[Console]::CursorVisible = $false
while ($true) {
    [Console]::SetCursorPosition(0, $top)
    for ($i = 0; $i -lt $adapters.Count; $i++) {
        $a = $adapters[$i]
        $line = '{0,-28} {1,-18} {2}' -f $a.Name, $a.MacAddress, $a.Status
        $w = [Math]::Max(1, [Console]::WindowWidth - 4)
        if ($line.Length -gt $w) { $line = $line.Substring(0, $w) }
        if ($i -eq $sel) {
            Write-Host (' > ' + $line.PadRight($w)) -ForegroundColor Black -BackgroundColor Gray
        } else {
            Write-Host ('   ' + $line.PadRight($w))
        }
    }
    $k = [Console]::ReadKey($true)
    switch ($k.Key) {
        'UpArrow'   { $sel = ($sel - 1 + $adapters.Count) % $adapters.Count }
        'DownArrow' { $sel = ($sel + 1) % $adapters.Count }
        'Enter'     { break }
    }
    if ($k.Key -eq 'Enter') { break }
}
[Console]::CursorVisible = $true

$nic = $adapters[$sel]
Write-Host ''
Write-Host ("已選擇：{0}  {1}" -f $nic.Name, $nic.MacAddress)

# ---------- 輸入 IP ----------
while ($true) {
    $tail = (Read-Host "請輸入 IP 後兩段 $Prefix.").Trim()
    if ($tail -match '^(\d{1,3})\.(\d{1,3})$') {
        $c = [int]$Matches[1]; $d = [int]$Matches[2]
        if ($c -le 255 -and $d -ge 1 -and $d -le 253) { break }
    }
    Write-Host '格式錯誤，請輸入像 12.34 這樣的格式（第四段 1-253）' -ForegroundColor Red
}

$ip = "$Prefix.$c.$d"
$gw = "$Prefix.$c.254"

Write-Host ''
Write-Host "  網卡    : $($nic.Name)"
Write-Host "  IP      : $ip ($Mask)"
Write-Host "  Gateway : $gw"
Write-Host "  DNS     : $Dns1, $Dns2"
$ans = Read-Host '確定要套用嗎？[Y/n]'
if ($ans -match '^(n|no)$') { Write-Host '已取消'; return }

# ---------- 套用 ----------
$name = $nic.Name
netsh interface ipv4 set address name="$name" source=static address=$ip mask=$Mask gateway=$gw | Out-Host
if ($LASTEXITCODE -ne 0) { Write-Host '設定 IP 失敗' -ForegroundColor Red; return }
netsh interface ipv4 set dnsservers name="$name" source=static address=$Dns1 register=primary validate=no | Out-Host
netsh interface ipv4 add dnsservers name="$name" address=$Dns2 index=2 validate=no | Out-Host

Write-Host "完成！$name 已設定為 $ip" -ForegroundColor Green

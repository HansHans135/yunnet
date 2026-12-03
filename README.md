# yunnet
快速配置雲科網路設定

用上下鍵選擇網卡（顯示名稱與 MAC），輸入 IP 後兩段後自動設定：

- IP：`140.125.X.Y/24`
- Gateway：`140.125.X.254`
- DNS：`140.125.252.1`、`140.125.253.2`

## macOS / Linux

```bash
curl -fsSL https://raw.githubusercontent.com/HansHans135/yunnet/main/setup.sh | sudo bash
```

Linux 會依序使用 NetworkManager（nmcli）→ netplan → `ip` 指令（暫時性，重開機失效）。

## Windows（PowerShell）

```powershell
irm https://raw.githubusercontent.com/HansHans135/yunnet/main/setup.ps1 | iex
```

非系統管理員時會自動跳出 UAC 提權後重新執行。

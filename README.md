# yunnet
快速配置雲科網路設定

用上下鍵選擇網卡（顯示名稱與 MAC），輸入 IP 後兩段後自動設定：

- IP：`140.125.X.Y/24`
- Gateway：`140.125.X.254`
- DNS：`140.125.252.1`、`140.125.253.2`

## macOS / Linux

```bash
curl -fsSL https://yn.hans0805.me | bash
```

Linux 會依序使用 NetworkManager（nmcli）→ netplan → `ip` 指令（暫時性，重開機失效）。

## Windows

cmd：

```bat
curl -fsSL https://yn.hans0805.me | cmd
```

PowerShell：

```powershell
irm https://yn.hans0805.me | iex
```

會跳出 UAC，同意後在系統管理員 PowerShell 視窗中操作。

## 部署（Cloudflare Worker）

`worker.js` 依 User-Agent 回傳腳本：PowerShell → `setup.ps1`，curl / wget → `setup.sh`，瀏覽器 → 說明頁。
Windows 的 curl.exe UA 與 mac/linux 相同，所以 `setup.sh` 開頭是 bash/cmd 雙用：cmd 執行時會開啟系統管理員 PowerShell 跑 `setup.ps1`，bash 則把那段當 heredoc 略過。
也可以直接用 `/sh`、`/ps1` 指定。腳本內容從本 repo 的 `main` 分支讀取（快取 5 分鐘）。

```bash
npx wrangler deploy
```

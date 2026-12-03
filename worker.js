// yunnet Cloudflare Worker
// 依 User-Agent 回傳對應腳本：
//   PowerShell (irm/iwr)  -> setup.ps1
//   curl / wget / 其他 CLI -> setup.sh
//   瀏覽器                  -> 說明頁
// 也可直接指定：/sh、/ps1

const REPO = "HansHans135/yunnet";
const BRANCH = "main";
const RAW = `https://raw.githubusercontent.com/${REPO}/${BRANCH}`;

const HELP = `yunnet - 雲科網路固定 IP 快速設定

macOS / Linux:
  curl -fsSL https://yn.hans0805.me | bash

Windows (cmd):
  curl -fsSL https://yn.hans0805.me | cmd

Windows (PowerShell):
  irm https://yn.hans0805.me | iex
`;

function pick(req, path) {
  if (path === "/sh" || path === "/setup.sh") return "setup.sh";
  if (path === "/ps1" || path === "/setup.ps1") return "setup.ps1";
  const ua = (req.headers.get("user-agent") || "").toLowerCase();
  if (ua.includes("powershell")) return "setup.ps1";
  if (ua.startsWith("curl/") || ua.startsWith("wget/") || ua === "") return "setup.sh";
  if (ua.includes("mozilla")) return null; // 瀏覽器
  return "setup.sh";
}

export default {
  async fetch(req) {
    const path = new URL(req.url).pathname;
    const file = pick(req, path);

    if (!file) {
      const html = `<!DOCTYPE html><meta charset="utf-8"><title>yunnet</title>
<style>body{font-family:system-ui,sans-serif;max-width:640px;margin:3em auto;padding:0 1em;line-height:1.6}
pre{background:#f2f2f2;padding:.8em 1em;border-radius:6px;overflow-x:auto}</style>
<h1>yunnet</h1><p>雲科網路固定 IP 快速設定</p>
<h3>macOS / Linux</h3><pre>curl -fsSL https://yn.hans0805.me | bash</pre>
<h3>Windows（cmd）</h3><pre>curl -fsSL https://yn.hans0805.me | cmd</pre>
<h3>Windows（PowerShell）</h3><pre>irm https://yn.hans0805.me | iex</pre>
<p><a href="https://github.com/${REPO}">GitHub</a></p>`;
      return new Response(html, { headers: { "content-type": "text/html; charset=utf-8" } });
    }

    const res = await fetch(`${RAW}/${file}`, { cf: { cacheTtl: 300, cacheEverything: true } });
    if (!res.ok) {
      const msg = file === "setup.ps1"
        ? `Write-Host '下載腳本失敗 (${res.status})' -ForegroundColor Red`
        : `echo '下載腳本失敗 (${res.status})' >&2; exit 1`;
      return new Response(msg + "\n", { status: 502, headers: { "content-type": "text/plain; charset=utf-8" } });
    }
    return new Response(await res.text(), {
      headers: { "content-type": "text/plain; charset=utf-8", "cache-control": "no-store" },
    });
  },
};

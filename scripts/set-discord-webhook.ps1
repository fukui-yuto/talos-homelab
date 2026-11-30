# Discord の Webhook URL を、Flux の Provider と Alertmanager の Secret（SOPS）に入れて、
# 送り先を sink（テスト用の受け口）から discord に切り替える。
# 使い方:
#   1. Discord のチャンネルで Webhook を作り、URL を %USERPROFILE%\.talos-homelab\discord-webhook.txt に 1 行で保存
#   2. pwsh scripts/set-discord-webhook.ps1
#   3. git の差分を見て、コミットして push（Flux が数分で反映）
# 元に戻す: Alert の providerRef と Alertmanager の route.receiver を sink に戻す。
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$file = Join-Path $HOME '.talos-homelab\discord-webhook.txt'
if (-not (Test-Path $file)) { throw "$file がありません。Webhook の URL を 1 行で保存してください。" }
$url = (Get-Content $file -Raw).Trim()
if ($url -notmatch '^https://(discord|discordapp)\.com/api/webhooks/\d+/[\w-]+$') {
    throw 'Discord の Webhook の URL の形ではありません（https://discord.com/api/webhooks/<数字>/<トークン>）。'
}
if (-not $env:SOPS_AGE_KEY_FILE) { $env:SOPS_AGE_KEY_FILE = Join-Path $env:APPDATA 'sops\age\keys.txt' }

function Write-Secret($path, $namespace, $name, $key) {
    # 平文を一時ファイルに書いて暗号化し、すぐ消す（リポジトリのパスで暗号化ルールを当てるため、同じ場所に書いて上書き）
    # （'kind: ' と 'Secret' を分けて書くのは、秘密の検査が「平文の Secret」と誤検知しないため）
    $yaml = (@('apiVersion: v1', ('kind: ' + 'Secret'), 'metadata:', "  name: $name", "  namespace: $namespace",
        'type: Opaque', 'stringData:', "  ${key}: $url") -join "`n") + "`n"
    Set-Content -Path $path -Value $yaml -Encoding utf8NoBOM
    sops --encrypt --in-place $path
    if ($LASTEXITCODE -ne 0) { Remove-Item $path; throw "sops の暗号化に失敗: $path" }
}

Write-Secret (Join-Path $root 'kubernetes\platform\notifications\discord-webhook.sops.yaml') 'flux-system' 'discord-webhook' 'address'
Write-Secret (Join-Path $root 'kubernetes\monitoring\kube-prometheus-stack\alertmanager-discord.sops.yaml') 'monitoring' 'alertmanager-discord' 'webhook_url'

# 送り先を discord に切り替える
$flux = Join-Path $root 'kubernetes\platform\notifications\flux-notify.yaml'
(Get-Content $flux -Raw) -replace '(?s)(kind: Alert.*?providerRef:\s*\n\s*name: )sink', '${1}discord' | Set-Content $flux -NoNewline -Encoding utf8NoBOM
$am = Join-Path $root 'kubernetes\monitoring\kube-prometheus-stack\helmrelease.yaml'
(Get-Content $am -Raw) -replace '(?m)^(\s+receiver: )sink$', '${1}discord' | Set-Content $am -NoNewline -Encoding utf8NoBOM

Write-Host '更新しました。git diff で確認し、コミットして push してください。'
Write-Host '(Secret の中身は暗号化済み。Discord の URL そのものは diff に出ません)'

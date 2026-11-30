<#
.SYNOPSIS
  talos/secrets.sops.yaml とパッチから controlplane.yaml と talosconfig を作る。
  出力はリポジトリの外（$HOME\.talos-homelab）。復号した秘密は使い終わったらすぐ消す。
#>
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
$out = Join-Path $HOME '.talos-homelab'
$node = '192.168.210.13'
New-Item -ItemType Directory -Force $out | Out-Null

$secrets = Join-Path $out 'secrets.yaml'
try {
  sops -d (Join-Path $repo 'talos\secrets.sops.yaml') | Set-Content -Encoding utf8NoBOM $secrets
  Push-Location $repo
  talosctl gen config homelab "https://${node}:6443" `
    --with-secrets $secrets `
    --config-patch-control-plane '@talos/patches/common.yaml' `
    --config-patch-control-plane '@talos/patches/network.yaml' `
    --config-patch-control-plane '@talos/patches/disk.yaml' `
    --config-patch-control-plane '@talos/patches/logging.yaml' `
    --config-patch-control-plane '@talos/patches/user-namespaces.yaml' `
    --output-types controlplane,talosconfig `
    --with-docs=false --with-examples=false `
    --output $out --force
  if ($LASTEXITCODE -ne 0) { throw 'gen config に失敗' }
} finally {
  Pop-Location -ErrorAction SilentlyContinue
  Remove-Item $secrets -ErrorAction SilentlyContinue
}

$tc = Join-Path $out 'talosconfig'
talosctl --talosconfig $tc config endpoint $node
talosctl --talosconfig $tc config node $node
talosctl validate --config (Join-Path $out 'controlplane.yaml') --mode metal
if ($LASTEXITCODE -ne 0) { throw 'validate に失敗' }
"生成しました: $out\controlplane.yaml, $out\talosconfig"

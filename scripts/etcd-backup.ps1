<#
.SYNOPSIS
  E2 の etcd スナップショットをこの PC に保存し、古いものを消す。
.DESCRIPTION
  保存先は %USERPROFILE%\.talos-homelab\backup\etcd-yyyyMMdd-HHmmss.snapshot（リポジトリの外）。
  -KeepDays（既定 14）より古い etcd-*.snapshot を消す。ただし最新の 1 つは必ず残す。
  復元の手順は docs/runbook.md の 4.2。
.EXAMPLE
  .\scripts\etcd-backup.ps1
  .\scripts\etcd-backup.ps1 -KeepDays 30
#>
param(
  [int]$KeepDays = 14,
  [string]$BackupDir = (Join-Path $HOME '.talos-homelab\backup')
)
$ErrorActionPreference = 'Stop'

# 失敗したら ntfy に通知してから、そのまま失敗させる（通知の失敗はここに影響しない: notify-ntfy.ps1）
try {
  $NodeIp = '192.168.210.13'
  if (-not $env:TALOSCONFIG) { $env:TALOSCONFIG = Join-Path $HOME '.talos-homelab\talosconfig' }

  New-Item -ItemType Directory -Force $BackupDir | Out-Null
  $file = Join-Path $BackupDir "etcd-$(Get-Date -Format yyyyMMdd-HHmmss).snapshot"

  talosctl -n $NodeIp etcd snapshot $file
  if ($LASTEXITCODE -ne 0) { throw "talosctl etcd snapshot が失敗しました（終了コード $LASTEXITCODE）" }
  if (-not (Test-Path $file) -or (Get-Item $file).Length -eq 0) { throw "スナップショットが空です: $file" }

  # 古いものを消す（今回のファイルは残す）
  $limit = (Get-Date).AddDays(-$KeepDays)
  Get-ChildItem $BackupDir -Filter 'etcd-*.snapshot' |
    Where-Object { $_.FullName -ne $file -and $_.LastWriteTime -lt $limit } |
    ForEach-Object { Write-Host "削除: $($_.Name)"; Remove-Item $_.FullName }

  $kept = @(Get-ChildItem $BackupDir -Filter 'etcd-*.snapshot')
  Write-Host "保存: $file（$([math]::Round((Get-Item $file).Length / 1MB, 1)) MB）。手元に $($kept.Count) 個"
} catch {
  & (Join-Path $PSScriptRoot 'notify-ntfy.ps1') -Title 'etcd backup failed' -Message "etcd のスナップショットの保存に失敗しました: $_"
  throw
}

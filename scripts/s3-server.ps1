<#
.SYNOPSIS
  バックアップ先の S3 互換サーバーを起動する（前面で動き続ける。止めると両方止まる）。
.DESCRIPTION
  - rclone serve s3 を 127.0.0.1:39001 だけで待ち受けさせる（ループバックなので Windows の許可画面は出ない）。
  - 外（E2 の Pod）からは 0.0.0.0:39000 で受ける。受けるのは python.exe の中継（scripts/tcp-relay.py）。
    Windows の受信規則に python.exe の許可があり、管理者なしで通せるため。
  - データ: %USERPROFILE%\.talos-homelab\s3\（直下のフォルダがバケット）。鍵: s3.env。
  - 普段はタスクスケジューラ（scripts/register-s3-task.ps1）がログオン時に起動する。手で動かすなら:
.EXAMPLE
  .\scripts\s3-server.ps1
#>
param(
  [int]$Port = 39000,
  [int]$InnerPort = 39001
)
$ErrorActionPreference = 'Stop'

$base = Join-Path $HOME '.talos-homelab'
$rclone = Join-Path $base 'bin\rclone.exe'
$data = Join-Path $base 's3'
$envFile = Join-Path $base 's3.env'
if (-not (Test-Path $rclone) -or -not (Test-Path $envFile)) {
  throw "先に scripts\setup-s3-server.ps1 を実行してください"
}
$cfg = @{}
Get-Content $envFile | ForEach-Object { if ($_ -match '^([A-Z0-9_]+)=(.*)$') { $cfg[$Matches[1]] = $Matches[2] } }

# python.exe の本体（pyenv のシムではなく実体。受信規則はパスで決まるため）
$py = (& python -c 'import sys; print(sys.executable)').Trim()
$relay = Join-Path $PSScriptRoot 'tcp-relay.py'

$procs = @()
try {
  # 鍵がコマンドラインに出るのは、ユーザーのプロセス一覧だけ（この PC は 1 人用）。
  $procs += Start-Process $rclone -WindowStyle Hidden -PassThru -ArgumentList @(
    'serve', 's3', $data, '--addr', "127.0.0.1:$InnerPort",
    '--auth-key', "$($cfg['S3_ACCESS_KEY']),$($cfg['S3_SECRET_KEY'])")
  $procs += Start-Process $py -WindowStyle Hidden -PassThru -ArgumentList @(
    '-I', $relay, "0.0.0.0:$Port", "127.0.0.1:$InnerPort")
  Write-Host "$(Get-Date -Format s) S3 サーバー起動: 0.0.0.0:$Port -> 127.0.0.1:$InnerPort（データ: $data）"
  # どちらかが止まったら、残りも止めて終わる（タスクが再起動する）
  while (-not ($procs | Where-Object { $_.HasExited })) { Start-Sleep 5 }
  Write-Host "$(Get-Date -Format s) 片方が止まったので終了します"
} finally {
  $procs | Where-Object { -not $_.HasExited } | Stop-Process -Force -ErrorAction SilentlyContinue
}

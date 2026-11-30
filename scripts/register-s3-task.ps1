<#
.SYNOPSIS
  s3-server.ps1（バックアップ先の S3 サーバー）をタスクスケジューラに登録する（ログオン時に起動）。
.DESCRIPTION
  - 今のユーザーで、ログオン中だけ動く（管理者の権限は要らない）。
  - 止まったら 1 分後に自動で再起動する（最大 999 回）。実行時間の上限は無し。
  - 出力は %USERPROFILE%\.talos-homelab\s3-server.log に追記する。
.EXAMPLE
  .\scripts\register-s3-task.ps1                     # 登録して、すぐ起動する
  Start-ScheduledTask -TaskName talos-homelab-s3     # 手で起動
  Stop-ScheduledTask  -TaskName talos-homelab-s3     # 止める（rclone と中継も止まる）
  Unregister-ScheduledTask -TaskName talos-homelab-s3 -Confirm:$false
#>
param(
  [string]$TaskName = 'talos-homelab-s3'
)
$ErrorActionPreference = 'Stop'

$script = Join-Path $PSScriptRoot 's3-server.ps1'
$log = Join-Path $HOME '.talos-homelab\s3-server.log'
New-Item -ItemType Directory -Force (Split-Path $log) | Out-Null
$pwsh = (Get-Command pwsh).Source

$command = @"
`$ErrorActionPreference = 'Stop'
try {
  & '$script' *>&1 | Add-Content -Encoding utf8 '$log'
} catch {
  "`$(Get-Date -Format s) ERROR `$_" | Add-Content -Encoding utf8 '$log'
  exit 1
}
"@
$encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($command))

$user = "$env:USERDOMAIN\$env:USERNAME"
$action = New-ScheduledTaskAction -Execute $pwsh -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -EncodedCommand $encoded"
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
$settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew `
  -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Settings $settings `
  -Description 'talos-homelab: バックアップ先の S3 互換サーバー（rclone serve s3 と中継。scripts/s3-server.ps1）' -Force | Out-Null

Start-ScheduledTask -TaskName $TaskName
Write-Host "登録して起動しました: $TaskName（ログオン時に自動起動）。ログ: $log"

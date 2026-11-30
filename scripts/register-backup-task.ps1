<#
.SYNOPSIS
  etcd-backup.ps1 を Windows のタスクスケジューラに登録する（毎日）。
.DESCRIPTION
  - 今のユーザーで、ログオン中だけ動く（管理者の権限は要らない）。
  - 決めた時刻に PC が止まっていたら、次に起きたときに動く（StartWhenAvailable）。
  - 出力は %USERPROFILE%\.talos-homelab\backup\backup.log に追記する。
    失敗はタスクの「前回の実行結果」（0 以外）と、このログの「ERROR」の行で分かる。
    イベントログに書くにはソースの登録（管理者）が要るので、ログファイルにした。
.EXAMPLE
  .\scripts\register-backup-task.ps1              # 毎日 21:00
  .\scripts\register-backup-task.ps1 -At 12:30
  Get-ScheduledTaskInfo -TaskName talos-homelab-etcd-backup   # 前回の結果と次回
  Unregister-ScheduledTask -TaskName talos-homelab-etcd-backup -Confirm:$false
#>
param(
  [string]$At = '21:00',
  [string]$TaskName = 'talos-homelab-etcd-backup'
)
$ErrorActionPreference = 'Stop'

$script = Join-Path $PSScriptRoot 'etcd-backup.ps1'
$log = Join-Path $HOME '.talos-homelab\backup\backup.log'
New-Item -ItemType Directory -Force (Split-Path $log) | Out-Null
$pwsh = (Get-Command pwsh).Source

# 失敗したら ERROR の行を残し、終了コード 1 で終わる（タスクの結果に出る）
$command = @"
`$ErrorActionPreference = 'Stop'
try {
  "`$(Get-Date -Format s) 開始" | Add-Content -Encoding utf8 '$log'
  & '$script' *>&1 | Add-Content -Encoding utf8 '$log'
  "`$(Get-Date -Format s) 完了" | Add-Content -Encoding utf8 '$log'
} catch {
  "`$(Get-Date -Format s) ERROR `$_" | Add-Content -Encoding utf8 '$log'
  exit 1
}
"@
$encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($command))

$action = New-ScheduledTaskAction -Execute $pwsh -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -EncodedCommand $encoded"
$trigger = New-ScheduledTaskTrigger -Daily -At $At
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 15) -MultipleInstances IgnoreNew
Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Settings $settings `
  -Description 'talos-homelab: etcd のスナップショットを保存し、古いものを消す（scripts/etcd-backup.ps1）' -Force | Out-Null

Write-Host "登録しました: $TaskName（毎日 $At）。ログ: $log"

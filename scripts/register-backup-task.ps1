<#
.SYNOPSIS
  バックアップのタスク 2 つ（etcd の保存と、別ディスクへの写し）を Windows のタスクスケジューラに登録する（毎日）。
.DESCRIPTION
  - talos-homelab-etcd-backup（21:00）: etcd-backup.ps1
  - talos-homelab-offdisk-copy（21:30）: copy-backup-offdisk.ps1（S3 と etcd を I: に写して確かめる）
  - 今のユーザーで、ログオン中だけ動く（管理者の権限は要らない）。
  - 決めた時刻に PC が止まっていたら、次に起きたときに動く（StartWhenAvailable）。
  - 出力は %USERPROFILE%\.talos-homelab\backup\ の backup.log（etcd）と offdisk-task.log（写し。
    写しの詳細は copy-backup-offdisk.ps1 が offdisk.log にも書く）に追記する。
    失敗はタスクの「前回の実行結果」（0 以外）と、ログの「ERROR」の行で分かる。ntfy にも通知が飛ぶ。
    イベントログに書くにはソースの登録（管理者）が要るので、ログファイルにした。
  - 登録するスクリプトのパスは -ScriptRoot（既定はこのファイルのあるフォルダ）。
    worktree から登録するときは本体を指す: -ScriptRoot J:\GitHub\talos-homelab\scripts
.EXAMPLE
  .\scripts\register-backup-task.ps1              # etcd 21:00、写し 21:30
  .\scripts\register-backup-task.ps1 -At 12:30 -CopyAt 13:00
  Get-ScheduledTaskInfo -TaskName talos-homelab-etcd-backup   # 前回の結果と次回
  Get-ScheduledTaskInfo -TaskName talos-homelab-offdisk-copy
  Unregister-ScheduledTask -TaskName talos-homelab-offdisk-copy -Confirm:$false
#>
param(
  [string]$At = '21:00',
  [string]$CopyAt = '21:30',
  [string]$TaskName = 'talos-homelab-etcd-backup',
  [string]$CopyTaskName = 'talos-homelab-offdisk-copy',
  [string]$ScriptRoot = $PSScriptRoot
)
$ErrorActionPreference = 'Stop'

$logDir = Join-Path $HOME '.talos-homelab\backup'
New-Item -ItemType Directory -Force $logDir | Out-Null
$pwsh = (Get-Command pwsh).Source

function Register-DailyTask([string]$Name, [string]$ScriptName, [string]$Time, [string]$LogFile, [int]$Minutes, [string]$Description) {
  $script = Join-Path $ScriptRoot $ScriptName
  # 失敗したら ERROR の行を残し、終了コード 1 で終わる（タスクの結果に出る）
  $command = @"
`$ErrorActionPreference = 'Stop'
try {
  "`$(Get-Date -Format s) 開始" | Add-Content -Encoding utf8 '$LogFile'
  & '$script' *>&1 | Add-Content -Encoding utf8 '$LogFile'
  if (`$LASTEXITCODE) { throw "終了コード `$LASTEXITCODE" }
  "`$(Get-Date -Format s) 完了" | Add-Content -Encoding utf8 '$LogFile'
} catch {
  "`$(Get-Date -Format s) ERROR `$_" | Add-Content -Encoding utf8 '$LogFile'
  exit 1
}
"@
  $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($command))
  $action = New-ScheduledTaskAction -Execute $pwsh -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -EncodedCommand $encoded"
  $trigger = New-ScheduledTaskTrigger -Daily -At $Time
  $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes $Minutes) -MultipleInstances IgnoreNew
  Register-ScheduledTask -TaskName $Name -Action $action -Trigger $trigger -Settings $settings -Description $Description -Force | Out-Null
  Write-Host "登録しました: $Name（毎日 $Time）。スクリプト: $script。ログ: $LogFile"
}

Register-DailyTask $TaskName 'etcd-backup.ps1' $At (Join-Path $logDir 'backup.log') 15 'talos-homelab: etcd のスナップショットを保存し、古いものを消す（scripts/etcd-backup.ps1）'
Register-DailyTask $CopyTaskName 'copy-backup-offdisk.ps1' $CopyAt (Join-Path $logDir 'offdisk-task.log') 60 'talos-homelab: S3 と etcd のバックアップを I: に写して確かめる（scripts/copy-backup-offdisk.ps1）'

<#
.SYNOPSIS
  S3 のデータと etcd のスナップショットを、別のディスクの I:\talos-homelab-backup\ に写す（2つ目の写し）。
.DESCRIPTION
  元: %USERPROFILE%\.talos-homelab\s3\（CNPG の WAL・Velero）と ...\backup\etcd-*.snapshot（どちらも C: の NVMe）
  先: I:\talos-homelab-backup\{s3,etcd}\（WD 3TB HDD。物理的に別のディスク）

  方式: rclone sync + --backup-dir。
  - 単純な sync だと、元が壊れて空になったとき写しまで空になる。そこで、元から消えた・上書きされた
    ファイルは削除せず、先の _deleted\<s3|etcd>\yyyyMMdd\ に移して残す。
  - _deleted の日付フォルダは -KeepDeletedDays（既定 30）日たったら消す。
  - etcd-backup.ps1 は 14 日より古いスナップショットを消すので、写しの側には 30 日ぶん長く残る。
  - 元のファイルが 0 個のときは、sync せず失敗にする（空の元で写しを空にしない二重の備え）。
  写した後に rclone check --one-way（元の全ファイルが先に同じ中身であること）で確かめ、
  S3 は書き込み中の WAL とぶつかりうるので、不一致のときは 1 回だけ写し直して確かめ直す。
  ログは %USERPROFILE%\.talos-homelab\backup\offdisk.log に追記する。失敗したら ntfy に通知する
  （通知の失敗はここの成否に影響しない）。
.EXAMPLE
  .\scripts\copy-backup-offdisk.ps1
  .\scripts\copy-backup-offdisk.ps1 -Dest D:\other -KeepDeletedDays 60
#>
param(
  [string]$Dest = 'I:\talos-homelab-backup',
  [int]$KeepDeletedDays = 30
)
$ErrorActionPreference = 'Stop'
$base = Join-Path $HOME '.talos-homelab'
$rclone = Join-Path $base 'bin\rclone.exe'
$log = Join-Path $base 'backup\offdisk.log'
$notify = Join-Path $PSScriptRoot 'notify-ntfy.ps1'
New-Item -ItemType Directory -Force (Split-Path $log) | Out-Null

function Write-Log([string]$m) {
  $line = "$(Get-Date -Format s) $m"
  Write-Host $line
  Add-Content -Encoding utf8 $log $line
}

# rclone を実行し、出力をログに足して終了コードを返す
function Invoke-Rclone([string[]]$RcloneArgs) {
  $out = & $rclone @RcloneArgs 2>&1 | ForEach-Object { "$_" }
  $code = $LASTEXITCODE
  if ($out) { Add-Content -Encoding utf8 $log $out }
  return $code
}

$sw = [Diagnostics.Stopwatch]::StartNew()
try {
  Write-Log '開始'
  if (-not (Test-Path $rclone)) { throw "rclone が見つかりません: $rclone（scripts/setup-s3-server.ps1）" }
  if (-not (Test-Path 'I:\')) { throw 'I: ドライブがありません（ディスクが外れている？）' }

  $stamp = Get-Date -Format yyyyMMdd
  $sets = @(
    @{ Name = 's3';   Src = (Join-Path $base 's3');     Filter = @() }
    @{ Name = 'etcd'; Src = (Join-Path $base 'backup'); Filter = @('--include', 'etcd-*.snapshot', '--exclude', '*') }
  )
  foreach ($s in $sets) {
    $count = @(Get-ChildItem $s.Src -Recurse -File -ErrorAction Stop | Where-Object { $s.Name -ne 'etcd' -or $_.Name -like 'etcd-*.snapshot' }).Count
    if ($count -eq 0) { throw "元にファイルがありません: $($s.Src)（空の元で写しを空にしないため止めました）" }

    $dst = Join-Path $Dest $s.Name
    $del = Join-Path $Dest "_deleted\$($s.Name)\$stamp"
    $syncArgs = @('sync', $s.Src, $dst, '--backup-dir', $del, '--create-empty-src-dirs', '--stats-one-line', '-v') + $s.Filter
    $code = Invoke-Rclone $syncArgs
    if ($code -ne 0) { throw "rclone sync ($($s.Name)) が失敗しました（終了コード $code）" }

    $checkArgs = @('check', $s.Src, $dst, '--one-way', '--stats-one-line') + $s.Filter
    $code = Invoke-Rclone $checkArgs
    if ($code -ne 0) {
      Write-Log "$($s.Name): 一致しないので 1 回だけ写し直します（書き込み中のファイルかもしれない）"
      Start-Sleep -Seconds 10
      $code = Invoke-Rclone $syncArgs
      if ($code -eq 0) { $code = Invoke-Rclone $checkArgs }
      if ($code -ne 0) { throw "rclone check ($($s.Name)) が一致しません（終了コード $code）" }
    }
    $files = @(Get-ChildItem $dst -Recurse -File)
    $mb = [math]::Round((($files | Measure-Object Length -Sum).Sum) / 1MB, 1)
    Write-Log "$($s.Name): 一致を確認（先に $($files.Count) ファイル、$mb MB）"
  }

  # _deleted の古い日付フォルダを消す
  $limit = (Get-Date).AddDays(-$KeepDeletedDays).ToString('yyyyMMdd')
  Get-ChildItem (Join-Path $Dest '_deleted') -Directory -ErrorAction SilentlyContinue | ForEach-Object {
    Get-ChildItem $_.FullName -Directory | Where-Object { $_.Name -match '^\d{8}$' -and $_.Name -lt $limit } | ForEach-Object {
      Write-Log "削除（$KeepDeletedDays 日より古い）: $($_.FullName)"
      Remove-Item $_.FullName -Recurse -Force
    }
  }
  Write-Log "完了（$([math]::Round($sw.Elapsed.TotalSeconds, 1)) 秒）"
} catch {
  Write-Log "ERROR $_"
  & $notify -Title 'offdisk backup failed' -Message "別ディスクへのバックアップの写しに失敗しました: $_"
  exit 1
}

<#
.SYNOPSIS
  バックアップ先の S3 互換サーバー（rclone serve s3）を、この PC に用意する（1 回だけ）。
.DESCRIPTION
  - rclone の公式リリース（GitHub）を、SHA256SUMS で確かめてから %USERPROFILE%\.talos-homelab\bin\ に置く。
  - アクセスキーを乱数で作り、%USERPROFILE%\.talos-homelab\s3.env に書く（リポジトリの外。すでにあれば作り直さない）。
  - データの置き場（%USERPROFILE%\.talos-homelab\s3\）とバケット（フォルダ）を作る。
  管理者の権限は要らない。クラスタ側の鍵（SOPS の Secret）は s3.env の値から別に作る。
.EXAMPLE
  .\scripts\setup-s3-server.ps1
#>
param(
  [string]$Version = 'v1.76.0',
  [string[]]$Buckets = @('cnpg-backups', 'velero')
)
$ErrorActionPreference = 'Stop'

$base = Join-Path $HOME '.talos-homelab'
$bin = Join-Path $base 'bin'
$data = Join-Path $base 's3'
$envFile = Join-Path $base 's3.env'
New-Item -ItemType Directory -Force $bin, $data | Out-Null

# 1. rclone（公式リリースをチェックサムで確かめる）
$exe = Join-Path $bin 'rclone.exe'
$have = if (Test-Path $exe) { (& $exe version | Select-Object -First 1) } else { '' }
if ($have -notlike "*$Version*") {
  $url = "https://github.com/rclone/rclone/releases/download/$Version"
  $zipName = "rclone-$Version-windows-amd64.zip"
  $tmp = Join-Path ([IO.Path]::GetTempPath()) "rclone-$([guid]::NewGuid())"
  New-Item -ItemType Directory $tmp | Out-Null
  try {
    Invoke-WebRequest "$url/$zipName" -OutFile (Join-Path $tmp $zipName)
    Invoke-WebRequest "$url/SHA256SUMS" -OutFile (Join-Path $tmp 'SHA256SUMS')
    $line = Select-String -Path (Join-Path $tmp 'SHA256SUMS') -Pattern ([regex]::Escape($zipName)) | Select-Object -First 1
    if (-not $line) { throw "SHA256SUMS に $zipName が無い" }
    $want = ($line.Line -split '\s+')[0].ToLower()
    $got = (Get-FileHash (Join-Path $tmp $zipName) -Algorithm SHA256).Hash.ToLower()
    if ($want -ne $got) { throw "チェックサムが合わない（期待 $want / 実際 $got）" }
    Expand-Archive (Join-Path $tmp $zipName) (Join-Path $tmp 'x')
    Copy-Item (Get-ChildItem (Join-Path $tmp 'x') -Recurse -Filter rclone.exe).FullName $exe -Force
  } finally {
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
  }
}
Write-Host "rclone: $(& $exe version | Select-Object -First 1)"

# 2. アクセスキー（既にあれば残す。作り直すとクラスタ側の Secret も替えが要る）
if (-not (Test-Path $envFile)) {
  $rng = [Security.Cryptography.RandomNumberGenerator]
  function New-RandomString([int]$n, [string]$chars) {
    $bytes = New-Object byte[] $n
    $rng::Fill($bytes)
    -join ($bytes | ForEach-Object { $chars[$_ % $chars.Length] })
  }
  $ak = 'GK' + (New-RandomString 18 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789')
  $sk = New-RandomString 40 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789'
  Set-Content -Path $envFile -Encoding ascii -Value "S3_ACCESS_KEY=$ak`nS3_SECRET_KEY=$sk"
  Write-Host "鍵を作りました: $envFile（リポジトリには入れない）"
} else {
  Write-Host "鍵は既にあります: $envFile"
}

# 3. バケット（rclone serve s3 は、直下のフォルダをバケットとして見せる）
foreach ($b in $Buckets) { New-Item -ItemType Directory -Force (Join-Path $data $b) | Out-Null }
Write-Host "データの置き場: $data（バケット: $($Buckets -join ', ')）"

<#
.SYNOPSIS
  クラスタ内の ntfy にバックアップ失敗の通知を送る。送れなくても例外にせず、常に正常終了する。
.DESCRIPTION
  宛先は https://ntfy.home.arpa/homelab-backup。
  - 名前解決に依存しないよう、curl の --resolve で ntfy.home.arpa を 192.168.210.240（Gateway）に固定する。
    IP に直接つなぐ方式と違い、SNI と証明書の名前が合うので TLS の検証もそのまま通る。
  - Windows の curl.exe（schannel）は自己署名 CA に失効情報が無いので --ssl-no-revoke が要る
    （.claude/wiki/patterns/windows-curl-schannel-revoke.md）。
  - CA は、Windows に入れてあればそれで、無ければ ~/.talos-homelab/homelab-root-ca.crt があれば --cacert で渡す。
    どちらも無く検証で失敗したときだけ、最後の手段として -k（検証なし）でもう一度送る。
    通知の本文に秘密は入れないので、盗み見・なりすましのリスクより「通知が届くこと」を優先した。
  - 本文は日本語なので UTF-8 の一時ファイルで渡す（PowerShell 7 の引数の文字化けを避ける）。
  - 通知の失敗はバックアップの失敗にしない（警告を出して正常終了する）。
.EXAMPLE
  .\scripts\notify-ntfy.ps1 -Title 'etcd backup failed' -Message '失敗しました'
#>
param(
  [Parameter(Mandatory)][string]$Title,
  [Parameter(Mandatory)][string]$Message
)
$ErrorActionPreference = 'Continue'
try {
  $url = 'https://ntfy.home.arpa/homelab-backup'
  $ip = '192.168.210.240'
  $ca = Join-Path $HOME '.talos-homelab\homelab-root-ca.crt'
  $body = Join-Path ([IO.Path]::GetTempPath()) "ntfy-$([guid]::NewGuid()).txt"
  [IO.File]::WriteAllText($body, "$Message ($env:COMPUTERNAME, $(Get-Date -Format s))", [Text.UTF8Encoding]::new($false))
  try {
    # Title ヘッダーは ASCII のみ（日本語は本文に書く）
    $common = @('-sS', '--max-time', '15', '--ssl-no-revoke', '--resolve', "ntfy.home.arpa:443:$ip",
      '-H', "Title: $Title", '-H', 'Priority: high', '-H', 'Tags: warning', '--data-binary', "@$body")
    $extra = @()
    if (Test-Path $ca) { $extra = @('--cacert', $ca) }
    $out = & curl.exe @common @extra $url 2>&1
    if ($LASTEXITCODE -ne 0) {
      $first = "$out"
      $out = & curl.exe @common '-k' $url 2>&1
      if ($LASTEXITCODE -ne 0) { Write-Warning "ntfy への通知に失敗しました: $first / $out" }
      else { Write-Host "ntfy へ通知しました（TLS の検証なし。理由: $first）" }
    } else { Write-Host 'ntfy へ通知しました' }
  } finally { Remove-Item $body -ErrorAction SilentlyContinue }
} catch {
  Write-Warning "ntfy への通知で例外: $_"
}
exit 0

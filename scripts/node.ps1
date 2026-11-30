<#
.SYNOPSIS
  E2（Talos ノード）をこの PC から操作する。
.EXAMPLE
  .\scripts\node.ps1 status    # 応答の有無と Talos の版、サービスの状態
  .\scripts\node.ps1 start     # Wake-on-LAN で起動し、API が応答するまで待つ
  .\scripts\node.ps1 stop      # talosctl shutdown
  .\scripts\node.ps1 reboot    # talosctl reboot
#>
param(
  [Parameter(Mandatory)][ValidateSet('status', 'start', 'stop', 'reboot')][string]$Action,
  [int]$TimeoutSec = 300
)
$ErrorActionPreference = 'Stop'

# 公開してよい値（docs/hardware.md と同じ）
$NodeIp = '192.168.210.13'
$Mac = '84:47:09:4d:5f:2d'
$Broadcast = '192.168.210.255'
# talosconfig はリポジトリの外に置く
if (-not $env:TALOSCONFIG) { $env:TALOSCONFIG = Join-Path $HOME '.talos-homelab\talosconfig' }

function Test-Api {
  $c = New-Object Net.Sockets.TcpClient
  try { return ($c.ConnectAsync($NodeIp, 50000).Wait(1000) -and $c.Connected) } catch { return $false } finally { $c.Dispose() }
}

function Send-MagicPacket {
  $bytes = $Mac -split '[:-]' | ForEach-Object { [Convert]::ToByte($_, 16) }
  $packet = [byte[]](@(0xFF) * 6 + ($bytes * 16))
  $udp = New-Object Net.Sockets.UdpClient
  try {
    $udp.EnableBroadcast = $true
    foreach ($addr in @($Broadcast, '255.255.255.255')) {
      foreach ($port in 7, 9) { [void]$udp.Send($packet, $packet.Length, $addr, $port) }
    }
  } finally { $udp.Close() }
}

function Wait-Api([bool]$Up) {
  $deadline = (Get-Date).AddSeconds($TimeoutSec)
  while ((Get-Date) -lt $deadline) {
    if ((Test-Api) -eq $Up) { return $true }
    Start-Sleep -Seconds 5
  }
  return $false
}

switch ($Action) {
  'status' {
    if (-not (Test-Api)) { "停止中（$NodeIp`:50000 が応答しない）"; exit 1 }
    "起動中（$NodeIp）"
    talosctl -n $NodeIp version --short
    talosctl -n $NodeIp services
  }
  'start' {
    if (Test-Api) { "既に起動しています（$NodeIp）"; exit 0 }
    "Wake-on-LAN を送信: $Mac"
    Send-MagicPacket
    if (Wait-Api $true) { "起動しました（$NodeIp）" } else { "${TimeoutSec}秒以内に応答しませんでした。BIOS の WoL 設定と電源を確かめてください"; exit 1 }
  }
  'stop' {
    talosctl -n $NodeIp shutdown --wait=false
    if (Wait-Api $false) { '停止しました' } else { '停止を確認できませんでした'; exit 1 }
  }
  'reboot' {
    talosctl -n $NodeIp reboot --wait=false
    Start-Sleep -Seconds 20
    if (Wait-Api $true) { "再起動しました（$NodeIp）" } else { '再起動後に応答しませんでした'; exit 1 }
  }
}

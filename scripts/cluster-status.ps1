<#
.SYNOPSIS
  クラスタの状態を短いテキストで要約する。人が見ても、AI に読ませても、1 回で全体が分かるようにする。
.DESCRIPTION
  見るもの: Talos の API とヘルス、ノード、Flux の同期、Pod、PVC、発火中のアラート、証明書、etcd のバックアップ。
  問題がある項目だけ詳細を出す。終了コードは 0=正常 / 1=注意あり / 2=異常あり。
.EXAMPLE
  .\scripts\cluster-status.ps1            # 要約
  .\scripts\cluster-status.ps1 -Fast      # talosctl health（約 10〜60 秒）を省く
#>
param(
  [switch]$Fast,
  [int]$CertWarnDays = 14,
  [int]$BackupWarnDays = 7,
  [int]$RestartWarn = 5
)
$ErrorActionPreference = 'Stop'

# 公開してよい値（docs/hardware.md と同じ）
$NodeIp = '192.168.210.13'
if (-not $env:TALOSCONFIG) { $env:TALOSCONFIG = Join-Path $HOME '.talos-homelab\talosconfig' }
if (-not $env:KUBECONFIG) { $env:KUBECONFIG = Join-Path $HOME '.talos-homelab\kubeconfig' }
$BackupDir = Join-Path $HOME '.talos-homelab\backup'

# Docker Desktop の古い kubectl が PATH の先に来るので、winget で入れた方を優先する
$kubectl = (Get-Command kubectl -All | Where-Object Source -like '*WinGet*' | Select-Object -First 1).Source
if (-not $kubectl) { $kubectl = 'kubectl' }

$results = [System.Collections.Generic.List[object]]::new()
function Add-Result([string]$Name, [ValidateSet('OK', 'WARN', 'NG')][string]$Level, [string]$Summary, [string[]]$Details = @()) {
  $results.Add([pscustomobject]@{ Name = $Name; Level = $Level; Summary = $Summary; Details = $Details })
}

function Get-Kube([string]$Resource, [string[]]$Extra = @('-A')) {
  $out = & $kubectl get $Resource @Extra -o json 2>&1
  if ($LASTEXITCODE -ne 0) { throw ($out | Out-String).Trim() }
  return @((($out | Out-String) | ConvertFrom-Json).items)
}

function Get-Ready($Obj) {
  $c = @($Obj.status.conditions) | Where-Object { $_.type -eq 'Ready' } | Select-Object -First 1
  if (-not $c) { return [pscustomobject]@{ status = 'Unknown'; message = '状態がまだ無い' } }
  return $c
}

function Format-Age([datetime]$Time) {
  $s = ((Get-Date).ToUniversalTime() - $Time.ToUniversalTime())
  if ($s.TotalDays -ge 1) { return '{0:N0}日' -f [math]::Floor($s.TotalDays) }
  if ($s.TotalHours -ge 1) { return '{0:N0}時間' -f [math]::Floor($s.TotalHours) }
  return '{0:N0}分' -f [math]::Max(0, [math]::Floor($s.TotalMinutes))
}

function Short([string]$Text, [int]$Max = 160) {
  $t = ($Text -replace '\s+', ' ').Trim()
  if ($t.Length -gt $Max) { return $t.Substring(0, $Max) + '…' } else { return $t }
}

# 1. Talos の API（ここが落ちていたら他は見ない）
$tcp = New-Object Net.Sockets.TcpClient
try { $up = $tcp.ConnectAsync($NodeIp, 50000).Wait(2000) -and $tcp.Connected } catch { $up = $false } finally { $tcp.Dispose() }
if (-not $up) {
  Add-Result 'Talos' 'NG' "$NodeIp`:50000 に届かない（電源断・ネットワーク・メンテナンスモードの別 IP）" @('起動: .\scripts\node.ps1 start')
} else {
  if ($Fast) {
    $ver = (& talosctl -n $NodeIp -e $NodeIp version --short 2>&1 | Select-String 'Tag:' | Select-Object -Last 1) -replace '.*Tag:\s*', ''
    Add-Result 'Talos' 'OK' "API 応答あり（$ver、health は省略）"
  } else {
    $h = & talosctl -n $NodeIp -e $NodeIp health --wait-timeout 60s 2>&1
    if ($LASTEXITCODE -eq 0) { Add-Result 'Talos' 'OK' 'talosctl health がすべて通過' }
    else { Add-Result 'Talos' 'NG' 'talosctl health が失敗' @($h | Select-Object -Last 5 | ForEach-Object { Short "$_" }) }
  }
}

# 2〜8. Kubernetes 側
$kubeOk = $up
if ($kubeOk) {
  try { $nodes = Get-Kube 'nodes' @() } catch { $kubeOk = $false; Add-Result 'Kubernetes' 'NG' 'API サーバーに繋がらない' @((Short $_.Exception.Message)) }
}
if ($kubeOk) {
  # ノード
  $bad = foreach ($n in $nodes) {
    $r = Get-Ready $n
    if ($r.status -ne 'True') { "$($n.metadata.name): Ready=$($r.status) $(Short $r.message 100)" }
  }
  $vers = ($nodes | ForEach-Object { $_.status.nodeInfo.kubeletVersion } | Sort-Object -Unique) -join ', '
  if ($bad) { Add-Result 'ノード' 'NG' "$(@($bad).Count)/$($nodes.Count) 台が Ready でない" @($bad) }
  else { Add-Result 'ノード' 'OK' "$($nodes.Count) 台すべて Ready（$vers）" }

  # Flux
  $kinds = 'gitrepositories.source.toolkit.fluxcd.io', 'helmrepositories.source.toolkit.fluxcd.io',
  'kustomizations.kustomize.toolkit.fluxcd.io', 'helmreleases.helm.toolkit.fluxcd.io'
  $fluxBad = @(); $fluxWarn = @(); $count = 0
  foreach ($k in $kinds) {
    foreach ($o in (Get-Kube $k)) {
      $count++
      $id = "$($o.kind)/$($o.metadata.namespace)/$($o.metadata.name)"
      if ($o.spec.suspend) { $fluxWarn += "$id は停止中（suspend）"; continue }
      $r = Get-Ready $o
      if ($r.status -ne 'True') { $fluxBad += "$id Ready=$($r.status): $(Short $r.message)" }
    }
  }
  $rev = (Get-Kube 'gitrepositories.source.toolkit.fluxcd.io' @('-n', 'flux-system') |
    Where-Object { $_.metadata.name -eq 'flux-system' }).status.artifact.revision
  $revShort = if ($rev) { ($rev -replace '^(.*@sha1:)?(.{7}).*', '$2') } else { '不明' }
  if ($fluxBad) { Add-Result 'Flux' 'NG' "$($fluxBad.Count)/$count 件が Ready でない（Git は $revShort）" ($fluxBad + $fluxWarn) }
  elseif ($fluxWarn) { Add-Result 'Flux' 'WARN' "停止中のものがある（Git は $revShort）" $fluxWarn }
  else { Add-Result 'Flux' 'OK' "$count 件すべて同期済み（Git は $revShort）" }

  # Pod
  $pods = Get-Kube 'pods'
  $podBad = @(); $podWarn = @()
  foreach ($p in $pods) {
    $id = "$($p.metadata.namespace)/$($p.metadata.name)"
    $phase = $p.status.phase
    if ($phase -eq 'Succeeded') { continue }
    $states = @($p.status.initContainerStatuses) + @($p.status.containerStatuses) | Where-Object { $_ }
    $waiting = $states | Where-Object { $_.state.waiting } | ForEach-Object { $_.state.waiting.reason } | Select-Object -Unique
    $notReady = @($p.status.containerStatuses | Where-Object { $_ -and -not $_.ready }).Count
    # Job の Pod（Trivy の走査など）は、動いている間は終わったコンテナが未 Ready になる。
    # 待ち（ImagePullBackOff など）が無く Running なら正常とみなす（ダッシュボードと同じ扱い）。
    $isJob = @($p.metadata.ownerReferences | Where-Object { $_.kind -eq 'Job' }).Count -gt 0
    if ($isJob -and $phase -eq 'Running' -and -not $waiting) { $notReady = 0 }
    if ($phase -ne 'Running' -or $notReady -gt 0) {
      $why = if ($waiting) { $waiting -join ',' } else { "phase=$phase、未 Ready のコンテナ $notReady" }
      $podBad += "$id $why（$(Format-Age ([datetime]$p.metadata.creationTimestamp)) 前に作成）"
    }
    $restarts = ($p.status.containerStatuses | Measure-Object restartCount -Sum).Sum
    if ($restarts -ge $RestartWarn) { $podWarn += "$id 再起動 $restarts 回" }
  }
  if ($podBad) { Add-Result 'Pod' 'NG' "$($podBad.Count)/$($pods.Count) 個が正常でない" ($podBad + $podWarn) }
  elseif ($podWarn) { Add-Result 'Pod' 'WARN' "すべて Running だが再起動が多いものがある" $podWarn }
  else { Add-Result 'Pod' 'OK' "$($pods.Count) 個すべて正常" }

  # PVC
  $pvcs = Get-Kube 'pvc'
  $pvcBad = $pvcs | Where-Object { $_.status.phase -ne 'Bound' } | ForEach-Object { "$($_.metadata.namespace)/$($_.metadata.name) $($_.status.phase)" }
  if ($pvcBad) { Add-Result 'PVC' 'NG' "$(@($pvcBad).Count)/$($pvcs.Count) 個が Bound でない" @($pvcBad) }
  else { Add-Result 'PVC' 'OK' "$($pvcs.Count) 個すべて Bound" }

  # アラート（Alertmanager に API サーバーのプロキシ経由で聞く。Watchdog と InfoInhibitor は常に出るので除く）
  $amPath = '/api/v1/namespaces/monitoring/services/kube-prometheus-stack-alertmanager:http-web/proxy/api/v2/alerts?active=true&silenced=false&inhibited=false'
  $raw = & $kubectl get --raw $amPath 2>&1
  if ($LASTEXITCODE -ne 0) {
    Add-Result 'アラート' 'WARN' 'Alertmanager から取れない（monitoring が未導入か起動中）' @((Short ($raw | Out-String)))
  } else {
    $alerts = @(($raw | Out-String | ConvertFrom-Json) | Where-Object { $_.labels.alertname -notin 'Watchdog', 'InfoInhibitor' })
    $lines = $alerts | ForEach-Object {
      $ns = if ($_.labels.namespace) { " ns=$($_.labels.namespace)" } else { '' }
      "[$($_.labels.severity)] $($_.labels.alertname)${ns}: $(Short ($_.annotations.summary ?? $_.annotations.description) 120)"
    } | Sort-Object -Unique
    $crit = @($alerts | Where-Object { $_.labels.severity -eq 'critical' }).Count
    if (-not $alerts) { Add-Result 'アラート' 'OK' '発火中なし' }
    elseif ($crit) { Add-Result 'アラート' 'NG' "$($alerts.Count) 件発火中（critical $crit）" @($lines) }
    else { Add-Result 'アラート' 'WARN' "$($alerts.Count) 件発火中" @($lines) }
  }

  # 証明書
  try {
    $certs = Get-Kube 'certificates.cert-manager.io'
    $certBad = @(); $certWarn = @()
    foreach ($c in $certs) {
      $id = "$($c.metadata.namespace)/$($c.metadata.name)"
      $r = Get-Ready $c
      if ($r.status -ne 'True') { $certBad += "$id Ready=$($r.status): $(Short $r.message)"; continue }
      if ($c.status.notAfter) {
        $days = ([datetime]$c.status.notAfter - (Get-Date)).TotalDays
        if ($days -lt $CertWarnDays) { $certWarn += "$id 残り $([math]::Floor($days)) 日" }
      }
    }
    if ($certBad) { Add-Result '証明書' 'NG' "$($certBad.Count)/$($certs.Count) 枚が Ready でない" ($certBad + $certWarn) }
    elseif ($certWarn) { Add-Result '証明書' 'WARN' "期限が $CertWarnDays 日を切ったものがある" $certWarn }
    else { Add-Result '証明書' 'OK' "$($certs.Count) 枚すべて有効（残り $CertWarnDays 日以上）" }
  } catch { Add-Result '証明書' 'WARN' 'cert-manager の CRD が無い（基盤が未導入か起動中）' }
}

# etcd のバックアップ（この PC に保存したもの）
$latest = Get-ChildItem $BackupDir -Filter 'etcd-*.snapshot' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $latest) { Add-Result 'etcd バックアップ' 'WARN' "$BackupDir に無い" @('取る: .\scripts\etcd-backup.ps1') }
elseif (((Get-Date) - $latest.LastWriteTime).TotalDays -gt $BackupWarnDays) {
  Add-Result 'etcd バックアップ' 'WARN' "最新が $(Format-Age $latest.LastWriteTime) 前（$BackupWarnDays 日より古い）" @('取る: .\scripts\etcd-backup.ps1')
} else { Add-Result 'etcd バックアップ' 'OK' "最新は $(Format-Age $latest.LastWriteTime) 前（$([math]::Round($latest.Length / 1MB)) MB）" }

# 出力
$ng = @($results | Where-Object Level -eq 'NG').Count
$warn = @($results | Where-Object Level -eq 'WARN').Count
$overall = if ($ng) { "異常 $ng・注意 $warn" } elseif ($warn) { "注意 $warn" } else { 'すべて正常' }
"クラスタの状態: $overall（$(Get-Date -Format 'yyyy-MM-dd HH:mm')）"
foreach ($r in $results) {
  $mark = @{ OK = '[OK]  '; WARN = '[注意]'; NG = '[異常]' }[$r.Level]
  "$mark $($r.Name): $($r.Summary)"
  foreach ($d in $r.Details) { "        - $d" }
}
exit $(if ($ng) { 2 } elseif ($warn) { 1 } else { 0 })

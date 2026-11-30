# MCP サーバー用の「読み取り専用」kubeconfig を作る（ロードマップ M8-1）。
# 出力: %USERPROFILE%\.talos-homelab\mcp-kubeconfig（リポジトリの外。トークンが入るのでコミットしない）。
#
# 仕組み: namespace ai の ServiceAccount mcp-readonly（kubernetes/ai/mcp/rbac.yaml。Secret は読めない）に、
#   `kubectl create token` で期限付きのトークンを発行し、その SA として入る kubeconfig を書く。
#
# 期限付きトークン（kubectl create token）を選んだ理由:
#   - 長期トークンの Secret（kubernetes.io/service-account-token）は失効せず、漏れたら SA を作り直すまで使われ続ける。
#   - 期限付きなら、漏れても期限で切れる。作り直しはこのスクリプトを再実行するだけ（既定 7 日）。
#   - クラスタ側に秘密が増えない（Secret を作らないので SOPS も要らない）。
#
# 使い方: pwsh scripts/mcp-kubeconfig.ps1 [-Duration 168h]
#   管理者の kubeconfig（~/.talos-homelab/kubeconfig）で発行する。期限が切れたら再実行する。
param(
  [string]$Duration = "168h",
  [string]$Out = (Join-Path $HOME ".talos-homelab\mcp-kubeconfig"),
  [string]$AdminKubeconfig = (Join-Path $HOME ".talos-homelab\kubeconfig")
)
$ErrorActionPreference = "Stop"
$env:KUBECONFIG = $AdminKubeconfig

# 管理者の kubeconfig から API サーバーの URL と CA を取る
$server = kubectl config view --minify --raw -o jsonpath='{.clusters[0].cluster.server}'
$ca = kubectl config view --minify --raw -o jsonpath='{.clusters[0].cluster.certificate-authority-data}'
$clusterName = kubectl config view --minify --raw -o jsonpath='{.clusters[0].name}'
if (-not $server -or -not $ca) { throw "管理者の kubeconfig から server / CA を読めませんでした: $AdminKubeconfig" }

# SA が無ければ（Flux の ai がまだ）止める
kubectl -n ai get serviceaccount mcp-readonly -o name | Out-Null
if ($LASTEXITCODE -ne 0) { throw "ServiceAccount ai/mcp-readonly がありません。Flux の ai が Ready になってから実行してください" }

$token = kubectl -n ai create token mcp-readonly --duration $Duration
if (-not $token) { throw "トークンを発行できませんでした" }

$dir = Split-Path $Out -Parent
New-Item -ItemType Directory -Force $dir | Out-Null

$yaml = @"
apiVersion: v1
kind: Config
clusters:
  - name: $clusterName
    cluster:
      server: $server
      certificate-authority-data: $ca
users:
  - name: mcp-readonly
    user:
      token: $token
contexts:
  - name: mcp-readonly
    context:
      cluster: $clusterName
      user: mcp-readonly
current-context: mcp-readonly
"@
Set-Content -Path $Out -Value $yaml -Encoding utf8NoBOM

# 自分だけが読めるようにする（Windows の ACL）
icacls $Out /inheritance:r /grant:r "${env:USERNAME}:(R,W)" | Out-Null

Write-Host "作成しました: $Out（期限 $Duration）"
Write-Host "確認:"
$env:KUBECONFIG = $Out
kubectl auth can-i get pods -A
kubectl auth can-i get secrets -A
kubectl auth can-i delete pods -A

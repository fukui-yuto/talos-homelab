# 2026-12-01 クラスタの画面と作り込み（Headlamp・状態要約・ダッシュボード・既定拒否・資源）

別のセッション（M2〜M8 の担当）と同時に作業した。触るファイルは SendMessage で事前に伝え合った。

## Headlamp ＋ Flux プラグイン（8683c93）
- 公式のプラグインイメージ ghcr.io/headlamp-k8s/headlamp-plugin-flux は v0.7.0 で止まっていた。Artifact Hub の版は 0.8.0。
- そこで、alpine をダイジェストで固定した init コンテナで、リリースの tarball を wget する。SHA256（Artifact Hub の archive-checksum）を確かめてから emptyDir に展開する形にした。プラグインマネージャー（npm、node:lts-alpine の latest）は使わない。
- チャートの既定では Headlamp の SA に cluster-admin が付く（clusterRoleBinding.create）。これを外し、ログインは期限付きのトークンにした（headlamp-viewer は view、headlamp-operator は view に加えて Flux の patch と Deployment の patch）。
- readOnlyRootFilesystem を付け、/tmp と plugins を emptyDir にしても起動した。/plugins に flux と prometheus が出る。viewer では Flux の一覧が 200、Secret が 403。

## 状態要約コマンド（6a6d84a）
- scripts/cluster-status.ps1 と .claude/skills/cluster-status。1項目1行で出し、終了コードは 0/1/2。jq が無いので PowerShell の ConvertFrom-Json で読む。
- Alertmanager には、API サーバーのプロキシ（services/kube-prometheus-stack-alertmanager:http-web/proxy/api/v2/alerts）で取りに行く。
- PowerShell の文字列で `$ns:` と書くと、スコープ付きの変数と解釈されて ParserError になる。`${ns}:` と書く。

## 既定拒否（M4-2、headlamp・sample）
- CiliumNetworkPolicy で `ingress: [{}]` と `egress: [{}]` を書いて既定拒否にし、必要な通信だけ許した。Gateway 経由の通信は fromEntities: ingress、プローブは host から来る。
- Headlamp の init コンテナが GitHub に出るので、toFQDNs と DNS の L7 ルール（matchPattern "*"）を入れた。github.com は release-assets.githubusercontent.com にリダイレクトする。
- 確認: 再起動してもプラグインの SHA256 照合が OK。default 名前空間から sample へつなぐと `Policy denied DROPPED` になった。

## ダッシュボード（M3-4、77327c8）
- push のあと、Cilium の values（ConfigMap の cilium-values を valuesFrom で読む）の変更が反映されなかった。helm-controller は、ConfigMap が変わっても HelmRelease の interval（30m）まで upgrade しない。`flux reconcile hr cilium` で反映させ、その後 ConfigMap に `reconcile.fluxcd.io/watch: Enabled` を付けた。
- Flux のリソース状態は、kube-state-metrics の customResourceState で出す。Cilium の ServiceMonitor は monitoring-configs 段に置く。

## 資源と優先度（d2bfeb2）
- PriorityClass は homelab-infra（1000000）と homelab-apps（1000、Never）。CPU は requests だけ。memory の limits は実測の最大の約2倍。
- 実測の履歴は作り直し後の約1時間分しかない。数日後に max_over_time で見直す。

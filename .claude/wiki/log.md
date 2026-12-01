# Wiki 作業ログ

- 2026-11-29: Wikiを作成

- 2026-11-29: リポジトリ作成。spec-interview で構成を決定し docs/design.md にまとめた（Cilium kube-proxyなし / Flux+SOPS(age) / local-path on UserVolume / Gateway API+cert-manager 自己署名CA / 固定IPは公開 / etcdバックアップはWindowsへ）。
- 2026-11-29: 実装手順1（ツール導入・age 鍵・.sops.yaml）。パターン sops-path-regex-windows を追加。
- 2026-11-30: 実装手順2（実機確認）。kexec で USB なしに Talos のメンテナンスモードを起動。遠隔操作の方針を design.md に追加。パターン kexec-remote-install / powershell-empty-arg を追加。
- 2026-11-30: 実装手順3・4（設定生成・インストール・bootstrap）。Crucial P2 の NVMe 不具合をカーネル引数で回避。SSD 起動と WoL を確認。パターン talos-usb-halt-if-installed / crucial-p2-write-zeroes を追加。
- 2026-11-30: 実装手順5（Gateway API v1.6.3 の CRD + Cilium 1.20.5 を helm で）。ノード Ready、DNS・Service・外向きを確認。
- 2026-11-30: 実装手順6（Flux 2.10.1 を読み取り専用 Deploy Key で bootstrap、sops-age Secret、Cilium と Gateway API CRD を Flux の infrastructure に移管）。LB の IP は 192.168.210.240〜249 に決定。
- 2026-11-30: 実装手順7（local-path・cert-manager・LB プール/L2・Gateway・metrics-server）。Flux を controllers → configs の 2 段に分割。kubelet の serverTLSBootstrap を Talos パッチに追加。
- 2026-11-30: ドキュメントの整備。最終構成の仕様 docs/architecture.md、動向と作業予定 docs/roadmap.md（M1 残り〜M8）、手順書 docs/runbook.md、kubernetes/README.md を新規作成し、README・design.md を更新。Flux の文書に「PAT を消すと Deploy Key も止まる」とあり、設計の「PAT は失効させる」と衝突しうるため roadmap の R0 で確かめる。
- 2026-11-30: 実装手順8（kube-prometheus-stack 93.9.0、grafana.home.arpa）・9（サンプルのメモ帳、sample.home.arpa、Pod を消してもデータが残る）・10（etcd snapshot の取得）。パターン windows-curl-schannel-revoke を追加。
- 2026-11-30: 秘密情報の流出防止を仕組み化（check-secrets.sh、pre-commit/pre-push フック、Actions の secret-scan、GitHub の push protection、--no-verify の deny）。パターン gh-active-account-404 を追加。
- 2026-11-30: etcd の復元（runbook 4.2）を実機で通した。約6分。etcd と PVC で戻る時点がずれることを確かめた。
- 2026-11-30: 作り直し訓練（手順11）を実機で通した。約20分。Flux は PAT なしの Deploy Key 方式に変えた（R0 解決）。パターン talos-rebuild-without-usb を追加。M1 完了。
- 2026-12-01: ポートフォリオ向けの仕上げ（README の図・画面・見どころ、CI の検査）と M2-3・M2-4。Flux が GitHub の取得で固まったので外部マニフェストを vendor/ に取り込んだ。パターン flux-remote-resource-hang を追加。
- 2026-12-01: Headlamp＋Flux プラグイン、状態要約コマンド（cluster-status）、M3-4 ダッシュボード、M4-2 既定拒否（headlamp・sample）、requests・limits と PriorityClass。パターン helmrelease-valuesfrom-watch・headlamp-plugin-pinned を追加。
- 2026-12-01: M2 の自動化（Renovate を Actions で、Flux の通知と Alertmanager の受け口、LAN 向け CoreDNS）。CoreDNS はファイルケイパビリティで落ちたので NET_BIND_SERVICE を足した。
- 2026-12-01: M3 観測。Loki・Alloy・Tempo・OBI を入れ、VictoriaLogs と実測で比べて Loki を採用（パターン loki-vs-victorialogs）。busybox のトレースは取れず Gatus を対象にした。
- 2026-12-01: M4 セキュリティ。VAP/MAP・Kyverno・Trivy Operator・Tetragon。Kyverno 1.20 は旧形式のポリシーを拒否（パターン vap-vs-kyverno）。
- 2026-12-01: M5 データ。PC 上の S3（rclone ＋ python の中継）、CloudNativePG の時点復元、Velero。hostPath の PV を Velero が飛ばす件を解決。
- 2026-12-01: M7 新機能の実験6件（パターン talos-user-namespaces-sysctl・gateway-listenerset-experiment）。M6 Tailscale は準備のみ。
- 2026-12-01: M8 AI。読み取り専用の MCP サーバー、Ollama の実測（パターン ollama-cpu-e2）、kagent は実用にならず外した（パターン kagent-small-model）。
- 2026-12-01: 文書を M2〜M8 の実装結果に合わせて更新（README・roadmap・architecture・runbook）。M5-3（データ込みの作り直し）は実施中。
- 2026-12-01: M5-3 データ込みの作り直しに成功（約20分半）。仕上げ: Gateway API の CRD も vendor 化、OBI の対象に Gatus、ダッシュボードの誤検知2件、Renovate の権限（パターン renovate-actions-repository-changed）で M2-1 完了（raw 2026-12-01-finish）。
- 2026-12-01: M7 の残り。Flux Operator の ResourceSet を既存の Flux に干渉させずに試した（パターン flux-operator-resourceset）。ExternalAuth は experimental チャネルのため見送り。
- 2026-12-01: M4-5 の残り。CNPG の全種類・OS で Critical（libxml2）は消えず修正待ち。Gatus の DB を minimal イメージにして High 以上を 98→73 に（raw 2026-12-01-cve）。
- 2026-12-01: Renovate PR #1（Gateway API v1.7.0）をマージ。保存済みの CRD の版と Cilium のビルド版で互換を確かめた。vendor-remote.sh を kubectl でも動き、失敗しても既存のファイルを壊さない形に（raw 2026-12-01-gateway-api-1.7）。
- 2026-12-01: cert-manager と kube-prometheus-stack のチャートを OCI（OCIRepository＋chartRef）に移行。cluster-status.ps1 の Job の Pod の誤検知を直した（raw 2026-12-01-gateway-api-1.7）。

# プロジェクトWiki 目次

WikiSkillループ: raw/（生ログ）→ patterns/（パターン）→ ../skills/（スキル）。詳しくはグローバルの `project-wiki` スキルを参照。

| パターン | 種別 | 問題 | 原因 | 対処 |
|---|---|---|---|---|
| [sops-path-regex-windows](patterns/sops-path-regex-windows.md) | 失敗 | sops が "no matching creation rules" | Windows のパスは `\` 区切り | path_regex を `[/\\]` で両対応 |
| [kexec-remote-install](patterns/kexec-remote-install.md) | 手順 | USB なしで Talos に入れ替えたい | メンテナンスモードの起動が要る | 既存 Linux から Image Factory の kernel/initramfs を kexec |
| [powershell-empty-arg](patterns/powershell-empty-arg.md) | 失敗 | ssh 鍵が使えない | PowerShell 7 で `'""'` が文字列 `""` になる | 空の引数は `''`。作った鍵を `-y -P ''` で確かめる |
| [talos-usb-halt-if-installed](patterns/talos-usb-halt-if-installed.md) | 失敗 | USB の Talos が Booting のまま API が開かない | ISO の halt_if_installed が SSD の Talos を見て停止 | SSD を消すか USB を抜く |
| [crucial-p2-write-zeroes](patterns/crucial-p2-write-zeroes.md) | 失敗 | etcd が Preparing のまま・XFS 破損 | Crucial P2 の WRITE_ZEROES タイムアウト | schematic にカーネル引数を足して入れ直す |
| [windows-curl-schannel-revoke](patterns/windows-curl-schannel-revoke.md) | 失敗 | curl.exe が revocation status is unknown | schannel が自己署名 CA の失効確認をする | `--ssl-no-revoke` を付ける |
| [gh-active-account-404](patterns/gh-active-account-404.md) | 失敗 | gh api の設定変更が 404 | アクティブアカウントが所有者でない | その1回だけ `GH_TOKEN=$(gh auth token -u 所有者)` |
| [talos-rebuild-without-usb](patterns/talos-rebuild-without-usb.md) | 手順 | 作り直しで起動しない・ノードを見失う | 素の reset はブート領域まで消す、STATE を消すと DHCP の IP になる | ラベルを指定して消し、ポート 50000 で探す |
| [flux-remote-resource-hang](patterns/flux-remote-resource-hang.md) | 失敗 | Flux の段が Reconciliation in progress のまま全部止まる | kustomization が GitHub の外部マニフェストを毎回取りに行き、取得が固まる | controller を再起動し、外部マニフェストは vendor/ に取り込む |
| [helmrelease-valuesfrom-watch](patterns/helmrelease-valuesfrom-watch.md) | 失敗 | values の ConfigMap を変えても Helm が upgrade しない | helm-controller は参照先の変更を監視しない（interval 待ち） | ConfigMap に `reconcile.fluxcd.io/watch: Enabled` |
| [headlamp-plugin-pinned](patterns/headlamp-plugin-pinned.md) | 手順 | Headlamp のプラグインを固定した版で入れたい | 公式イメージは遅れ、プラグインマネージャーは latest | init コンテナで tarball を SHA256 照合して展開 |
| [loki-vs-victorialogs](patterns/loki-vs-victorialogs.md) | 判断 | ログ基盤を Loki と VictoriaLogs のどちらにするか | 同じログで実測。VictoriaLogs が速く小さいが差は数十〜200ms | Grafana にそのまま繋がり、ログ→トレースが標準の Loki を採用 |
| [vap-vs-kyverno](patterns/vap-vs-kyverno.md) | 設計 | ポリシーを VAP/MAP と Kyverno のどちらで書くか。Kyverno 1.20 で ClusterPolicy が作れない | 1.20 は旧形式の kyverno.io/v1 を拒否する | 単純な検証・変更は VAP/MAP、生成・署名は Kyverno の新形式（GeneratingPolicy など） |
| [gateway-listenerset-experiment](patterns/gateway-listenerset-experiment.md) | 手順 | ListenerSet が Accepted=False（NotAllowed）。実験で変えた Gateway を戻したい | Gateway の allowedListeners が無い。Flux は Git に無いフィールドを消さない | allowedListeners を足し、実験後は json patch で明示的に消す |
| [talos-user-namespaces-sysctl](patterns/talos-user-namespaces-sysctl.md) | 失敗 | hostUsers: false の Pod が「no space left on device」で作れない | Talos の既定 sysctl user.max_user_namespaces=0 | SysctlConfig のパッチを足し、再起動なしで適用 |
| [ollama-cpu-e2](patterns/ollama-cpu-e2.md) | 性能 | CPU だけの E2 で Ollama を何に使えるか、メモリはいくつか | 3〜4B のモデルは6〜10トークン/秒 | 手で対話する用途なら可。メモリ上限は 6GiB |
| [kagent-small-model](patterns/kagent-small-model.md) | 失敗 | kagent に調査を頼むと1質問に4〜8分かかり答えも浅い | CPU の 4B モデルはエージェントのプロンプトとツール呼び出しに耐えない | 実測して外した（kagent・内蔵 PostgreSQL・MCP を削除） |
| [renovate-actions-repository-changed](patterns/renovate-actions-repository-changed.md) | 失敗 | Actions の Renovate が repository-changed で中断し、PR も Issue もできない | 実は commit status の権限（statuses: write）不足。Renovate がそれを repository-changed と報告する | permissions に statuses: write。調べるときは logLevel=debug で手動実行 |
| [flux-operator-resourceset](patterns/flux-operator-resourceset.md) | 実験 | Flux Operator を今の bootstrap 方式の Flux に干渉させずに試したい | FluxInstance を作ると既存の Flux を管理下に置く | 別 namespace に入れ FluxInstance は作らず ResourceSet だけ試す。CRD は手で消す |
| [flux-chartref-migration](patterns/flux-chartref-migration.md) | 手順 | HelmRelease を OCI（chartRef）に替えたい。dry-run が「either chart or chartRef must be set」 | クライアント側の apply は既存の chart を消さない | server-side apply（kustomize-controller）で dry-run。版は据え置きで替える |
| [cnpg-plugin-backup-metrics](patterns/cnpg-plugin-backup-metrics.md) | 失敗 | CNPG のバックアップの古さのアラートが常に鳴る | プラグイン方式ではコア版のメトリクスが 0 のまま | `barman_cloud_cloudnative_pg_io_*` を見る |
| [flux-alert-helmrelease-namespace](patterns/flux-alert-helmrelease-namespace.md) | 失敗 | 一部の HelmRelease の失敗が通知されない | Alert の `name: "*"` は Alert と同じ namespace だけ | HelmRelease を置く namespace ごとに書く |
| [renovate-kubernetes-manager-disabled](patterns/renovate-kubernetes-manager-disabled.md) | 失敗 | 素のマニフェストの image: 行に更新 PR が来ない | kubernetes manager の対象ファイルの既定が空 | managerFilePatterns と pinDigests を設定 |

## 生ログ（raw/）

| 日付 | ファイル | 内容 |
|---|---|---|
| 2026-11-29 | [tooling](raw/2026-11-29-tooling.md) | ツール導入・age 鍵 |
| 2026-11-30 | [kexec-install](raw/2026-11-30-kexec-install.md) | kexec で USB なしにメンテナンスモード |
| 2026-11-30 | [install-nvme](raw/2026-11-30-install-nvme.md) | インストールと NVMe の不具合 |
| 2026-11-30 | [monitoring-sample](raw/2026-11-30-monitoring-sample.md) | 監視とサンプルアプリ |
| 2026-11-30 | [secret-guard](raw/2026-11-30-secret-guard.md) | 秘密の流出防止の仕組み |
| 2026-12-01 | [m2](raw/2026-12-01-m2.md) | ポートフォリオの仕上げと M2（vendor 化） |
| 2026-12-01 | [ui-hardening](raw/2026-12-01-ui-hardening.md) | Headlamp・状態要約・ダッシュボード・既定拒否・資源と優先度 |
| 2026-12-01 | [ops](raw/2026-12-01-ops.md) | M2: Renovate・通知・LAN 向け DNS |
| 2026-12-01 | [observability](raw/2026-12-01-observability.md) | M3: Loki・Alloy・Tempo・OBI、比較の測定 |
| 2026-12-01 | [security](raw/2026-12-01-security.md) | M4: VAP/MAP・Kyverno・Trivy・Tetragon |
| 2026-12-01 | [data](raw/2026-12-01-data.md) | M5: PC 上の S3・CloudNativePG・Velero |
| 2026-12-01 | [lab](raw/2026-12-01-lab.md) | M7: 新機能の実験6件と M6 Tailscale の準備（M6 は後に削除） |
| 2026-12-01 | [ai](raw/2026-12-01-ai.md) | M8: MCP・Ollama・kagent |
| 2026-12-01 | [rebuild](raw/2026-12-01-rebuild.md) | M5-3: データ込みの作り直し訓練（約20分半） |
| 2026-12-01 | [lab2](raw/2026-12-01-lab2.md) | M7: Flux Operator と ResourceSet |
| 2026-12-01 | [cve](raw/2026-12-01-cve.md) | M4-5: CNPG イメージの脆弱性の比較と minimal への切り替え |
| 2026-12-01 | [finish](raw/2026-12-01-finish.md) | 取りまとめと仕上げ（vendor 化の残り、ダッシュボードの誤検知、Renovate の権限） |
| 2026-12-01 | [gateway-api-1.7](raw/2026-12-01-gateway-api-1.7.md) | Gateway API v1.7.0 への更新、vendor-remote.sh の直し、チャートの OCI 移行 |
| 2026-12-01 | [docs-beginner](raw/2026-12-01-docs-beginner.md) | 初心者向けの文書（getting-started・用語集・README の案内） |
| 2026-12-01 | [hardening2](raw/2026-12-01-hardening2.md) | 作り込み: バックアップ・NVMe のアラート、ntfy でスマホへ、バックアップの写し、ダイジェスト固定 |

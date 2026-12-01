# ロードマップ: 学ぶことと作業の予定

> 到達目標は [architecture.md](architecture.md)（最終構成の仕様）。この文書は「何を・なぜ・どの順で・どこまでやれば完了か」を決める。
> 作業が終わったらチェックを付け、日付と気づきを書く。学びと失敗は Wiki（[.claude/wiki/](../.claude/wiki/index.md)）にも残す。
> **進み具合（2026-12-01）**: M1〜M5・M7・M8 は完了（M5-3 のデータ込みの作り直しも成功）。M6（家の外から）は不要として取りやめた。試して外したもの（M8-2 kagent）や見送ったもの（M7 の ExternalAuth）も、各項目に正直に書いた。
> 版や動向は 2026-11-30 時点の調べ（下の「出典」）。導入するときは公式ドキュメント（context7）で確かめ直す。

## 1. 2026年後半の動向と、このラボで取り入れる理由

| 動向（2026-11 時点） | このラボでの扱い | 入れる所 |
|---|---|---|
| Kubernetes 1.37 が最新（1.38 が間近）。1.36 で **MutatingAdmissionPolicy** と **user namespaces** が GA、DRA の主要部分も GA。1.35 で **in-place の Pod のリソース変更**が GA | 新機能を1つずつ実験する | M7 |
| **ingress-nginx は 2026-03 に保守終了**。Gateway API が標準。v1.6 で TCPRoute/UDPRoute が Standard、Cilium 1.20 は ListenerSets・ExternalAuth・CORS に対応 | 既に Gateway API 構成。新機能を試す | M7 |
| Talos 1.14 で設定が `kind:` 形式のドキュメントに移行、インストーラーは Image Factory だけに | 対応済み（`talos/patches/`）。版の追従を自動化 | M2 |
| Flux 2.10（2026-10）: Alert/Provider が v1、HelmRelease で OCIRepository をその場で宣言できる、Flux Operator の ResourceSet | 通知を入れ、OCI の書き方を学ぶ | M2 / M7 |
| **Promtail は 2026-03 に EOL** → Grafana Alloy。eBPF の自動計装 **OBI が v1.0** | ログは Alloy、トレースは OBI | M3 |
| Loki と **VictoriaLogs** の比較が話題（高カーディナリティのログで VictoriaLogs が有利という評価） | 両方入れて比べ、片方を残す | M3 |
| **Kyverno が CNCF Graduated**（2026-03）。単純なポリシーは VAP/MAP で書ける | 併用して使い分けを学ぶ | M4 |
| **Trivy の供給網攻撃**（2026-03、悪意ある版とタグの書き換え） | イメージや Action をダイジェスト（SHA）で固定する習慣を付ける | M4 |
| CloudNativePG 1.29 で拡張の扱いが刷新、1.30 系が現行 | DB を k8s で運用する | M5 |
| Velero が CNCF Sandbox 入り（2026-03） | PVC のバックアップと別クラスタへの復元 | M5 |
| AI × k8s: k8s 用 MCP サーバー、kagent（Thoughtworks Radar で Trial）、llm-d・KServe | MCP と kagent を試す。llm-d・KServe は GPU が無いので仕組みの理解だけ | M8 |
| Renovate は Flux の HelmRelease を読めるが、対象ファイルのパターン追加が要る。Talos は正規表現の manager で追う | 版更新を PR で受ける | M2 |

### 入れないもの（理由）

| もの | 理由 |
|---|---|
| ingress-nginx / MetalLB / kube-proxy | Cilium が同じ役割を持つ。ingress-nginx は保守終了 |
| Longhorn / Rook-Ceph | ノード1台・SSD 1枚では分散させる意味がない |
| Istio などのサービスメッシュ | シングルノードで効果が薄い。必要な部分は Cilium で試せる |
| External Secrets Operator | SOPS で足りる。一時保守が止まった経緯もある |
| Promtail | EOL |
| Ollama で iGPU（Vega 8）を使う構成 | 一次情報で対応が確かめられない。CPU で小さいモデルだけにする |
| 2台目のノード・HA | 機材が無い。必要になったら別の仕様を作る |

## 2. 全体の流れと日程の目安

週末に 3〜4 時間ずつ進める想定。順番は「壊れても戻せる」→「気づける」→「守る」→「データを守る」→「新機能」→「AI」。

| マイルストーン | 内容 | 目安 | 時期の目安 | 前提 |
|---|---|---|---|---|
| M1（残り） | 監視・サンプルアプリ・etcd バックアップ・仕上げ・作り直し訓練 | 4〜6 回 | 2026-12 前半 | — |
| M2 | 運用の自動化（Renovate・通知・定期バックアップ・DNS） | 3〜4 回 | 2026-12 後半 | M1 |
| M3 | 観測（ログ・トレース・ダッシュボード） | 4〜5 回 | 2027-01 | M2（通知） |
| M4 | セキュリティとポリシー | 4〜5 回 | 2027-01〜02 | M3（違反を見る画面） |
| M5 | データとバックアップ（CNPG・Velero・復元訓練） | 4〜5 回 | 2027-02 | バックアップ先の決定 |
| M7 | Kubernetes・Gateway API・Flux の新機能の実験 | 3〜4 回 | 2027-03 | M1 |
| M8 | AI × Kubernetes | 2〜3 回 | 2027-03 | M4（RBAC） |
| 継続 | 月1回の版・動向の見直し、四半期に1回の作り直し訓練 | 毎月 | 2027-01〜 | M2 |

M7・M8 は興味に応じて順番を入れ替えてよい。M7 は M1 のあとならいつでも挟める。

## 3. 作業の詳細

各作業の書き方: **ねらい**（何を学ぶか）／**手順**／**完了の条件**（コマンドで確かめられること）。

### M1 の残り（[design.md の手順](design.md#実装の手順小さく分けた順番) 8〜11）

- [x] **手順8 監視**（2026-11-30 コミット `510911e`）
  - ねらい: Prometheus Operator の CRD（ServiceMonitor など）と、Helm の values を Flux で管理する流れ。
  - 手順: kube-prometheus-stack を `monitoring` 段に置く → Grafana の HTTPRoute → hosts に `grafana.home.arpa` → CA を信頼（[runbook 6](runbook.md#6-windows-pc-側の準備)）。
  - 完了: `flux get kustomizations -A` で `monitoring` が Ready、`curl.exe -I https://grafana.home.arpa` が 200/302、Grafana でノードのダッシュボードが出る。
- [x] **手順9 サンプルアプリ**（2026-11-30 コミット `4654d69`。busybox の httpd と CGI のメモ帳、`restricted`、`https://sample.home.arpa`）
  - ねらい: アプリ1つに必要な部品（Deployment・Service・PVC・HTTPRoute・証明書・Pod Security）を自分で揃える。
  - 完了の確認: `curl.exe -I https://sample.home.arpa` が 200。メモを書く → `kubectl -n sample delete pod -l app=sample` → 再作成後もメモが残る。手順11の通し確認で改めて見る。
- [x] **手順10 etcd バックアップ**（2026-11-30: 復元を実機で確認 `c68a6bf`、スクリプト `42866b1`）
  - ねらい: Kubernetes の状態はすべて etcd にある、という仕組みの理解。
  - 手順: `scripts/etcd-backup.ps1` を作る（スナップショットを `%USERPROFILE%\.talos-homelab\backup\` に日付付きで保存、14日より古いものを消す）→ [runbook 4.2](runbook.md#42-etcd-から復元する-2026-11-30) の復元を実際に通す。
  - 完了: スナップショットができ、復元したクラスタで `kubectl get pods -A` が元どおり。runbook の 4章を ✅ にする。
- [x] **手順11 仕上げと作り直し訓練**（2026-11-30: reset から全部 Ready まで約20分、[runbook 5](runbook.md#5-作り直すゼロから同じ状態へ-2026-12-01-データ込み約20分半)。素の reset はブート領域まで消すので STATE・EPHEMERAL・u-local-path だけを消す、IP が DHCP に変わる、kubelet の CSR を手で承認、が詰まった所）
  - 手順: `talosctl reset` → [runbook 5](runbook.md#5-作り直すゼロから同じ状態へ-2026-12-01-データ込み約20分半) の手順で作り直す。詰まった所を runbook と Wiki に書く。README のチェックリストを更新。
  - 完了: [design.md の検証](design.md#検証方法最後に通しで確かめる)が全部通る。作り直しにかかった時間を runbook に書く。

### M2 運用の自動化

- [x] **R0 Flux の鍵の確認**（2026-11-30: 作り直しのときに PAT を使わない方式へ切り替えて解決。自前の SSH 鍵を読み取り専用の Deploy Key にし、bootstrap が作った古い鍵は削除した。[runbook 5.1](runbook.md#51-flux-を入れ直す-2026-11-30pat-なし)）
  - ねらい: Deploy Key と PAT の関係を理解する（Flux の文書には「PAT が消えると Deploy Key も止まる」とある）。
  - 手順: GitHub の PAT の一覧で bootstrap に使った PAT が残っているか確かめる → 失効済みなら `flux get sources git -A` が Ready か見る。止まるなら自前の鍵を Deploy Key に登録し `flux bootstrap git --private-key-file` に切り替える（または GitHub App）。
  - 完了: PAT を失効させた状態で、push から数分で反映される。結果を runbook 5.1 に書く。
- [x] **M2-1 Renovate**（2026-12-01 完了。Dependency Dashboard（Issue #3）に Cilium・cert-manager・kube-prometheus-stack・Talos が並び、PR #2（Headlamp の初期化コンテナの alpine 3.22→3.24）をマージして Flux が反映した）
  - 結果: GitHub App ではなく **GitHub Actions で自前実行**する方式にした（`.github/workflows/renovate.yml`、毎週月曜 6:00 JST と手動）。`renovate.json` は validator で検証済み。リポジトリ設定で「Actions が PR を作成・承認できる」を有効にした。外部マニフェストは `scripts/vendor-remote.sh` で `vendor/` に取り込む方式に変えた（GitHub から毎回取ると、取得が止まったときに Flux ごと固まったため。Renovate はスクリプトの版の行を書き換え、CI が取り込み忘れを落とす）。
  - つまずき: 何度実行しても `repository-changed` で中断し、Issue も PR もできなかった。debug のログで見ると、本当の原因は「ブランチに状態（commit status）を付ける権限が無い（`integration-unauthorized`）」で、Renovate はそれを `repository-changed` として報告していた。workflow の permissions に `statuses: write` を足して解決（[runbook 10.3](runbook.md#103-renovate)）。
  - 記録: [Wiki ops](../.claude/wiki/raw/2026-12-01-ops.md)
  - ねらい: 依存の版を宣言的に追う仕組み。リリースノートを読んで判断する習慣。
  - 完了の条件: Dependency Dashboard に Cilium・cert-manager・kube-prometheus-stack・Talos が並ぶ。PR を1つマージして Flux が反映する。
- [x] **M2-2 通知**（2026-12-01 完了）
  - 結果: Flux の Provider/Alert（v1）と Alertmanager の receiver（sink / null）を入れ、クラスタ内の受け口 `notifications/webhook-sink` に流して届くことを確かめた。外部への送信（Discord）は不要として取りやめた。
  - 記録: [Wiki ops](../.claude/wiki/raw/2026-12-01-ops.md)
  - 完了の条件: わざと壊したマニフェストを push すると数分で通知が届き、直すと解決の通知が届く。
- [x] **M2-3 基本のアラート**（2026-12-01: `kubernetes/monitoring/configs/`。平常時に鳴っているのは Watchdog だけ（シングルノードで鳴り続けるものは無かった）。ディスク（/var・local-path の空き 15%/5%）と証明書（cert-manager の ServiceMonitor、Ready でない・残り14日・metrics が取れない）を足した。閾値 0.999 の一時ルールで、発火して Alertmanager に届くことを確かめた。Flux の失敗は M2-2 の通知で扱う）
  - 手順: kube-prometheus-stack の既定ルールのうち、シングルノードで鳴り続けるもの（etcd のメンバー数、コントロールプレーンの冗長など）を止める → 足すもの: ディスクの残り（local-path・EPHEMERAL）、証明書の期限（cert-manager）、Flux の失敗、NVMe のエラー（ノードのログから、M3 以降）。
  - 完了の条件: 平常時に鳴っているアラートが 0。ディスクの閾値を一時的に下げて鳴ることを確かめる。
- [x] **M2-4 etcd の定期バックアップ**（2026-12-01: `scripts/register-backup-task.ps1` で毎日 21:00 に登録（管理者は不要、PC が止まっていたら次に起きたときに動く）。手で1回動かし、結果 0 とファイルを確かめた。イベントログにはソースの登録（管理者）が要るので、`backup\backup.log` の ERROR の行と、タスクの「前回の実行結果」で失敗が分かるようにした。「3日続けて増える」は 2026-12-04 に確かめる）
  - 手順: 手順10 のスクリプトを Windows のタスクスケジューラに登録（毎日、PC が起きている時間）。失敗したらイベントログに残す。
  - 完了の条件: 3日続けてファイルが増え、古いものが消えている。
- [x] **M2-5 名前解決を LAN 向け DNS で**（2026-12-01 完了。ルーターは触れないので、クラスタ内に CoreDNS（v1.14.7）を立て、`*.home.arpa → 192.168.210.240` を返す。LB の IP は `192.168.210.241`。ファイルケイパビリティで公式イメージが落ちたため `NET_BIND_SERVICE` を足した。[runbook 10.1](runbook.md#101-lan-向け-dns)）
  - 完了の条件: スマホ（家の Wi-Fi）からも `https://grafana.home.arpa` が開ける（CA は別途入れる）。PC やスマホの DNS を `192.168.210.241` に向けると、hosts の行が要らなくなる。

### M3 観測

- [x] **M3-1 Alloy とログ基盤**（2026-12-01 完了）
  - 結果: Loki 3.7.10（コミュニティ版チャート 21.2.3、単一バイナリ、20Gi・保持7日）と Alloy（Pod のログは Kubernetes API 経由なので restricted のまま動く）。Talos のログは `talos/patches/logging.yaml` で固定 ClusterIP `10.96.0.100`（:5170 / :5171）へ送り、kernel は `KmsgLogConfig`。Grafana の Explore で namespace を選んで Pod のログと Talos の `kernel` のログが見える。
  - 記録: [Wiki observability](../.claude/wiki/raw/2026-12-01-observability.md)
  - ねらい: ログの集め方（DaemonSet でノードのログを読む）と、ラベル設計（カーディナリティ）。
- [x] **M3-2 VictoriaLogs との比較**（2026-12-01 完了。**Loki を採用**し VictoriaLogs は削除）
  - 結果: 同じ約12.8万行で実測。検索・ディスク・設定の簡単さは VictoriaLogs が勝つが、差は数十〜200ms。Grafana にプラグイン無しで繋がり、ログ→トレース（derivedFields）が標準で書ける Loki を選んだ。[Wiki: loki-vs-victorialogs](../.claude/wiki/patterns/loki-vs-victorialogs.md)
- [x] **M3-3 トレース（OBI ＋ Tempo）**（2026-12-01 完了。対象は busybox ではなく **Gatus**）
  - 結果: Tempo（チャート 3.2.1）と OBI（v1.0.0、チャート 0.16.4）。サンプルアプリの busybox httpd は、リクエストごとに fork する作りで OBI がスパンを出せなかった。常駐の HTTP サーバー＋ PostgreSQL の Gatus を対象にして、`GET /health` と `SELECT`/`INSERT`（gatus-db）のトレースが Tempo と Grafana に出ることを確かめた。観測の limits 合計は約1.9GiB。
  - 記録: [Wiki observability](../.claude/wiki/raw/2026-12-01-observability.md)
- [x] **M3-4 ダッシュボードを Git で管理**（2026-12-01 完了）
  - 結果: Flux・Cilium・Hubble・cert-manager・ホームラボ概要を ConfigMap で配る。Flux の状態は kube-state-metrics の customResourceState で出す。values の ConfigMap には `reconcile.fluxcd.io/watch: Enabled` が要る（無いと反映が interval 待ち）。[Wiki: helmrelease-valuesfrom-watch](../.claude/wiki/patterns/helmrelease-valuesfrom-watch.md)

### M4 セキュリティとポリシー

- [x] **M4-1 Pod Security の段階を揃える**（2026-12-01 完了。全 namespace に `enforce` を明示。アプリは restricted、特権が要るものは privileged と理由のコメント）
- [x] **M4-2 NetworkPolicy（既定拒否）**（2026-12-01 完了。`headlamp` と `sample` で、別 namespace からの直接の通信が Hubble で `DROPPED`。ほかの namespace は、ラベル `homelab.dev/default-deny=true` で Kyverno が既定拒否を自動生成する方式（M4-4）に寄せた）
- [x] **M4-3 VAP / MAP**（2026-12-01 完了。VAP `homelab-no-latest-tag`・`homelab-require-requests`、MAP `homelab-default-labels`。ラベル `homelab.dev/policy=enforced` の namespace だけに適用。Warn+Audit で試してから Deny+Audit に上げ、拒否と理由のメッセージを確かめた）
- [x] **M4-4 Kyverno**（2026-12-01 完了。チャート 3.10.0／Kyverno 1.20.0。**1.20 は旧形式の `ClusterPolicy` の作成を拒否する**ので、新形式 `GeneratingPolicy`・`ImageValidatingPolicy` で書いた。`homelab.dev/default-deny=true` の namespace に既定拒否が自動でできる。署名検証は Audit で pass）。使い分けは [Wiki: vap-vs-kyverno](../.claude/wiki/patterns/vap-vs-kyverno.md)
- [x] **M4-5 Trivy Operator**（2026-12-01 完了。チャート 0.38.1、Grafana のダッシュボード付き。Critical 1件は Debian の libxml2 CVE-2026-6653 で、CNPG の minimal/standard/system の trixie・bookworm どれにもあり、版上げでは消せず Debian の修正版待ち。代わりに Gatus の DB を CNPG の **minimal イメージ（日時つきタグ＋ダイジェスト）に替えて High 以上を 98 → 73 件に減らした**。手動バックアップ → Flux で反映 → データが残っていることを psql で確かめた）
  - 結果: 最初の Critical は2件（Gatus の DB `postgresql:18.7-system-trixie` の libxml2 と、kagent の `postgres:18.6-alpine3.23`）。**kagent を外したことで1件が解消**した（版上げでの解消は試したが修正版が無かったものがある）。**残り1件（libxml2）は修正版が出ていないため未解消**。
- [x] **M4-6 Tetragon**（2026-12-01 完了。チャート 1.8.0。コンテナ内で起動したシェルの記録が残る。**`kubectl exec` で入ったシェルは kprobe の TracingPolicy には出ず**、`process_exec` のイベントで見える。メモリ上限は 256Mi で OOMKilled → 384Mi）
  - 記録: [Wiki security](../.claude/wiki/raw/2026-12-01-security.md)

### M5 データとバックアップ

- [x] **M5-0 バックアップ先**（2026-12-01 完了。この PC 上の **`rclone serve s3`**（v1.76.0）。管理者なしでは新しい exe の待ち受けが Windows のファイアウォールを通せないので、127.0.0.1 で待ち受け、既存の許可がある python の TCP 中継（`scripts/tcp-relay.py`、0.0.0.0:39000）で受ける。ログオン時に起動するタスク `talos-homelab-s3`。[runbook 9.1](runbook.md#91-バックアップ先の-s3この-windows-pc)）
- [x] **M5-1 CloudNativePG**（2026-12-01 完了。CNPG 1.30.2 ＋ Barman Cloud プラグイン v0.16.0。DB は Gatus v5.38.0 の `gatus-db`。毎日 20:00 にバックアップ。**時点指定の復元（PITR）の訓練に成功**。[runbook 9.2](runbook.md#92-cloudnativepg-の時点指定の復元)）
- [x] **M5-2 Velero**（2026-12-01 完了。Velero 1.18.2 ＋ Kopia。`sample-daily` を毎日 20:30、保持7日。namespace を消して戻すとデータの sha が一致。**local-path の PV は hostPath 型で Velero が黙って飛ばす**ので、StorageClass を `defaultVolumeType: local` にした。メモリ上限は 192Mi で OOMKilled → 384Mi。[runbook 9.3](runbook.md#93-velero-の復元)）
  - 記録: [Wiki data](../.claude/wiki/raw/2026-12-01-data.md)
- [x] **M5-3 作り直し訓練（データ込み）**（2026-12-01 完了。reset から全 15 段 Ready まで約18分半、データが戻るまで約20分半。sample のメモは Velero から、Gatus の DB は Git の `bootstrap.recovery` で S3 から自動で戻った。[runbook 5](runbook.md#5-作り直すゼロから同じ状態へ-2026-12-01-データ込み約20分半)、[Wiki](../.claude/wiki/raw/2026-12-01-rebuild.md)）
  - 完了の条件: `talosctl reset` から作り直し、Velero と CNPG から戻してアプリのデータが揃う。かかった時間を runbook に書く。

### M7 新機能の実験（`kubernetes/apps/lab/`、Flux の対象外。実験物はクラスタから消した）

各実験は「動かす → 何が起きたかを Wiki に書く → 消す」。結果の表は [README](../README.md#kubernetes-137-の新機能の実験m7)、詳細は [Wiki lab](../.claude/wiki/raw/2026-12-01-lab.md)。

- [x] in-place の Pod のリソース変更（1.35 GA）（2026-12-01: CPU は再起動なしで cgroup が変わる。メモリは `RestartContainer` で再起動。ノードを超える要求は admission で即拒否）
- [x] user namespaces（1.36 GA）（2026-12-01: Talos の sysctl `user.max_user_namespaces=0` が原因で「no space left on device」。`talos/patches/user-namespaces.yaml` で再起動なしに解決。[Wiki](../.claude/wiki/patterns/talos-user-namespaces-sysctl.md)）
- [x] Gateway API 1.6（2026-12-01: ListenerSet と TCPRoute が Cilium 1.20.5 で動いた。ListenerSet は Gateway の `allowedListeners` が先に要る。[Wiki](../.claude/wiki/patterns/gateway-listenerset-experiment.md)。ExternalAuth は試していない（HTTPRoute の ExternalAuth フィルターは Gateway API の experimental チャネルにしか無く、このクラスタは standard チャネルの CRD。試すにはクラスタ全体の CRD を experimental に替える必要があるため見送った））
- [x] Flux の OCI（2026-12-01: `OCIRepository` ＋ `chartRef` で約45秒で動いた。本番の cert-manager と kube-prometheus-stack も 2026-12-01 に移行した。HelmRelease の `chart.spec` を `chartRef` に替えると、同じリリースのまま Helm upgrade され、古い HelmChart は自動で消えた）
- [x] Flux Operator と ResourceSet（任意）（2026-12-01: Operator 0.63.1 を別 namespace に helm で入れ、FluxInstance は作らず ResourceSet だけ試した。inputs 2件から Namespace と ConfigMap を生成、input を消すと prune、ResourceSet を消すと全部 prune。既存の Flux 15 段は前後で Ready のまま。Operator と CRD は消した。[Wiki](../.claude/wiki/patterns/flux-operator-resourceset.md)。本番の移行はしない）
- [x] DRA（任意）（2026-12-01: `dra-example-driver` 0.5.0 の偽の GPU を ResourceClaim で割り当てて Pod から見えた。後始末で ResourceSlice を手で消す必要があった）

### M8 AI × Kubernetes

- [x] **M8-1 k8s 用 MCP サーバー（読み取り専用）**（2026-12-01 完了。`containers/kubernetes-mcp-server` 0.1.3、`read_only` と Secret 禁止の TOML、ServiceAccount `ai/mcp-readonly`。`scripts/mcp-kubeconfig.ps1` が期限付きトークン（168時間）で kubeconfig を作る。`.mcp.json` に `kubernetes-readonly` を登録。Secret の取得・削除・exec は `Forbidden` で拒否。`mcp-scan` は `snyk-agent-scan` に改名され `SNYK_TOKEN` が要るため未実施で、provenance と postinstall の有無を手で確かめた。[runbook 10.5](runbook.md#105-ai-から読むmcp)）
- [x] **M8-2 kagent**（2026-12-01 試して**外した**。kagent 0.10.7 ＋ Ollama の 4B モデルでは、1回の質問に 267〜503 秒かかり、Pod の一覧を呼ばずに終わるなど答えが浅く実用にならなかった。kagent・内蔵 PostgreSQL・クラスタ内の MCP サーバーを消した。[Wiki: kagent-small-model](../.claude/wiki/patterns/kagent-small-model.md)）
- [x] **M8-3 Ollama（CPU・任意）**（2026-12-01 完了。Ollama 0.40.18。qwen3:4b は 6〜8 トークン/秒・Pod のメモリ最大 4.1GiB、llama3.2:3b は 9.5 トークン/秒・3.0GiB。上限 6GiB。手で対話するなら使える。[Wiki: ollama-cpu-e2](../.claude/wiki/patterns/ollama-cpu-e2.md)）

### 作り込み（M1〜M8 のあとの点検で見つけた穴、2026-12-01）

- [x] **気づく仕組み**: Velero・CNPG のバックアップの失敗と古さ（26時間）のアラート8件、Loki の ruler で kernel ログの NVMe・I/O エラーを拾うアラート2件。CNPG はプラグイン方式なのでバックアップ時刻は `barman_cloud_cloudnative_pg_io_*` を見る（コア版のメトリクスは 0 のまま）。[Wiki](../.claude/wiki/patterns/cnpg-plugin-backup-metrics.md)
- [x] **通知をスマホへ**: webhook-sink をやめ、クラスタ内の ntfy（`https://ntfy.home.arpa`）に Alertmanager・Flux・Gatus・PC のバックアップの4経路を集めた。4経路とも届くことを確かめた。Flux の Alert が HelmRelease を4つの namespace しか見ていなかったので7つ足した。[runbook 10.2](runbook.md#102-通知)
- [x] **バックアップの2つ目の写し**: S3 と etcd を別の物理ディスク（`I:`）へ毎日写す。[runbook 9.1.1](runbook.md#911-別のディスクへの写し)。PC ごと失う災害には効かない（家の外の写しは未実施）。
- [x] **イメージのダイジェスト固定**: 自分で書く image を `tag@sha256` にした。Renovate の kubernetes manager が既定で無効で `image:` 行を更新していなかったので有効にし、`pinDigests` を付けた。ダイジェストの無い Pod は VAP `homelab-image-digest`（Warn＋Audit）で見せる。チャートが作る Pod（51個中43個）はまだダイジェストが無い。

### 継続して行うこと

- [ ] **毎月**: Renovate の PR の消化、Kubernetes・Talos・Cilium・Flux のリリースノートを読み、この文書の「動向」表を更新。サポート切れの版（Kubernetes 1.35 は 2027-02-28 まで）に注意。
- [ ] **四半期ごと**: 作り直し訓練（runbook 5）。かかった時間を記録して、短くする。
- [ ] **作業のたび**: Wiki に記録（生ログ → パターン）。同じ種類の作業が2回あったらスキル化を検討（例: 「Flux にコンポーネントを足す手順」）。

## 4. 学ぶときの読み物（一次情報）

| 分野 | 読むもの |
|---|---|
| Talos | https://docs.siderolabs.com/talos/v1.14/ （What's new・Disaster recovery・Upgrading） |
| Kubernetes の新機能 | https://kubernetes.io/blog/2026/08/26/kubernetes-v1-37-release/ 、https://kubernetes.io/blog/2026/04/22/kubernetes-v1-36-release/ |
| Gateway API | https://gateway-api.sigs.k8s.io/ 、https://kubernetes.io/blog/2026/08/03/gateway-api-v1-6-release/ |
| Cilium | https://docs.cilium.io/ （Gateway API・LB IPAM・Network Policy・Hubble） |
| Flux | https://fluxcd.io/blog/2026/10/flux-v2.10.0/ 、https://fluxoperator.dev/ |
| Renovate | https://docs.renovatebot.com/modules/manager/flux/ |
| 観測 | https://grafana.com/docs/alloy/ 、https://opentelemetry.io/blog/2026/obi-v1-release/ |
| ポリシー | https://kubernetes.io/docs/reference/access-authn-authz/validating-admission-policy/ 、https://kyverno.io/docs/ |
| データ | https://cloudnative-pg.io/docs/ 、https://velero.io/docs/ |
| AI | https://www.cncf.io/projects/kagent/ 、https://github.com/containers/kubernetes-mcp-server |

## 出典と確かさ

2026-11-30 に Web で調べた。Kubernetes のリリース一覧・1.36/1.37 のブログ・Flux 2.10 のブログは本文を確認。それ以外は検索結果の要約に頼った部分があるため、各マイルストーンを始めるときに確かめ直す。特に未確認だったもの: Kubernetes 1.38 のリリース日、VolSync の現状、Tetragon の最新版、Ollama が Vega 8 で GPU を使えるか。

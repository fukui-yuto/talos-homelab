# ロードマップ: 学ぶことと作業の予定

> 到達目標は [architecture.md](architecture.md)（最終構成の仕様）。この文書は「何を・なぜ・どの順で・どこまでやれば完了か」を決める。
> 作業が終わったらチェックを付け、日付と気づきを書く。学びと失敗は Wiki（[.claude/wiki/](../.claude/wiki/index.md)）にも残す。
> 版や動向は 2026-11-30 時点の調べ（下の「出典」）。導入するときは公式ドキュメント（context7）で確かめ直す。

## 1. 2026年後半の動向と、このラボで取り入れる理由

| 動向（2026-11 時点） | このラボでの扱い | 入れる所 |
|---|---|---|
| Kubernetes 1.37 が最新（1.38 が間近）。1.36 で **MutatingAdmissionPolicy** と **user namespaces** が GA、DRA の主要部分も GA。1.35 で **in-place の Pod のリソース変更**が GA。1.37 で HPA の 0 台への縮小が Beta | 新機能を1つずつ実験する | M7 |
| **ingress-nginx は 2026-03 に保守終了**。Gateway API が標準。v1.6 で TCPRoute/UDPRoute が Standard、Cilium 1.20 は ListenerSets・ExternalAuth・CORS に対応 | 既に Gateway API 構成。新機能を試す | M7 |
| Talos 1.14 で設定が `kind:` 形式のドキュメントに移行、インストーラーは Image Factory だけに | 対応済み（`talos/patches/`）。版の追従を自動化 | M2 |
| Flux 2.10（2026-10）: Alert/Provider が v1、HelmRelease で OCIRepository をその場で宣言できる、Flux Operator の ResourceSet | 通知を入れ、OCI の書き方を学ぶ | M2 / M7 |
| **Promtail は 2026-03 に EOL** → Grafana Alloy。eBPF の自動計装 **OBI が v1.0** | ログは Alloy、トレースは OBI | M3 |
| Loki と **VictoriaLogs** の比較が話題（高カーディナリティのログで VictoriaLogs が有利という評価） | 両方入れて比べ、片方を残す | M3 |
| **Kyverno が CNCF Graduated**（2026-03）。単純なポリシーは VAP/MAP で書ける | 併用して使い分けを学ぶ | M4 |
| **Trivy の供給網攻撃**（2026-03、悪意ある版とタグの書き換え） | イメージや Action をダイジェスト（SHA）で固定する習慣を付ける | M4 |
| CloudNativePG 1.29 で拡張の扱いが刷新、1.30 系が現行 | DB を k8s で運用する | M5 |
| Velero が CNCF Sandbox 入り（2026-03） | PVC のバックアップと別クラスタへの復元 | M5 |
| Tailscale Operator 1.102（クラスタ内 peer relay など） | 家の外からの入口 | M6 |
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

週末に 3〜4 時間ずつ進める想定。順番は「壊れても戻せる」→「気づける」→「守る」→「データを守る」→「外から使う」→「新機能」→「AI」。

| マイルストーン | 内容 | 目安 | 時期の目安 | 前提 |
|---|---|---|---|---|
| M1（残り） | 監視・サンプルアプリ・etcd バックアップ・仕上げ・作り直し訓練 | 4〜6 回 | 2026-12 前半 | — |
| M2 | 運用の自動化（Renovate・通知・定期バックアップ・DNS） | 3〜4 回 | 2026-12 後半 | M1 |
| M3 | 観測（ログ・トレース・ダッシュボード） | 4〜5 回 | 2027-01 | M2（通知） |
| M4 | セキュリティとポリシー | 4〜5 回 | 2027-01〜02 | M3（違反を見る画面） |
| M5 | データとバックアップ（CNPG・Velero・復元訓練） | 4〜5 回 | 2027-02 | バックアップ先の決定 |
| M6 | 家の外から（Tailscale） | 1〜2 回 | 2027-02 | M4（守りを先に） |
| M7 | Kubernetes・Gateway API・Flux の新機能の実験 | 3〜4 回 | 2027-03 | M1 |
| M8 | AI × Kubernetes | 2〜3 回 | 2027-03 | M4（RBAC） |
| 継続 | 月1回の版・動向の見直し、四半期に1回の作り直し訓練 | 毎月 | 2027-01〜 | M2 |

M6〜M8 は興味に応じて順番を入れ替えてよい。M7 は M1 のあとならいつでも挟める。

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
- [x] **手順11 仕上げと作り直し訓練**（2026-11-30: reset から全部 Ready まで約20分、[runbook 5](runbook.md#5-作り直すゼロから同じ状態へ-2026-11-30約20分)。素の reset はブート領域まで消すので STATE・EPHEMERAL・u-local-path だけを消す、IP が DHCP に変わる、kubelet の CSR を手で承認、が詰まった所）
  - 手順: `talosctl reset` → [runbook 5](runbook.md#5-作り直すゼロから同じ状態へ-) の手順で作り直す。詰まった所を runbook と Wiki に書く。README のチェックリストを更新。
  - 完了: [design.md の検証](design.md#検証方法最後に通しで確かめる)が全部通る。作り直しにかかった時間を runbook に書く。

### M2 運用の自動化

- [x] **R0 Flux の鍵の確認**（2026-11-30: 作り直しのときに PAT を使わない方式へ切り替えて解決。自前の SSH 鍵を読み取り専用の Deploy Key にし、bootstrap が作った古い鍵は削除した。[runbook 5.1](runbook.md#51-flux-を入れ直す-2026-11-30pat-なし)）
  - ねらい: Deploy Key と PAT の関係を理解する（Flux の文書には「PAT が消えると Deploy Key も止まる」とある）。
  - 手順: GitHub の PAT の一覧で bootstrap に使った PAT が残っているか確かめる → 失効済みなら `flux get sources git -A` が Ready か見る。止まるなら自前の鍵を Deploy Key に登録し `flux bootstrap git --private-key-file` に切り替える（または GitHub App）。
  - 完了: PAT を失効させた状態で、push から数分で反映される。結果を runbook 5.1 に書く。
- [ ] **M2-1 Renovate**（2026-12-01: `renovate.json` を作り、validator で検証済み。残りは GitHub App のインストールと、Dependency Dashboard の確認。外部マニフェストは `scripts/vendor-remote.sh` で vendor/ に取り込む方式に変えた（GitHub から毎回取ると、取得が止まったときに Flux ごと固まったため）。Renovate はスクリプトの版の行を書き換え、CI が取り込み忘れを落とす）
  - ねらい: 依存の版を宣言的に追う仕組み。リリースノートを読んで判断する習慣。
  - 手順: GitHub App の Renovate をこのリポジトリだけに入れる → `renovate.json` に、Flux の manager の対象（`kubernetes/**/*.yaml`）、`minimumReleaseAge: "7 days"`、Talos のインストーラーと talosctl を追う正規表現の manager、Gateway API の CRD の URL を追う設定 → まず Dependency Dashboard の Issue で一覧が正しいか見る。
  - 完了: Dependency Dashboard に Cilium・cert-manager・kube-prometheus-stack・Talos が並ぶ。PR を1つマージして Flux が反映する。
- [ ] **M2-2 通知**
  - 通知先: **Discord**（2026-11-30 決定）。通知用のチャンネルと Webhook を作っておく。
  - 手順: Flux の Provider（v1、type は discord）と Alert で `error` を通知 → Alertmanager の通知先も同じ Discord に → Webhook の URL は SOPS。
  - 完了: わざと壊したマニフェストを push すると数分で通知が届き、直すと解決の通知が届く。
- [x] **M2-3 基本のアラート**（2026-12-01: `kubernetes/monitoring/configs/`。平常時に鳴っているのは Watchdog だけ（シングルノードで鳴り続けるものは無かった）。ディスク（/var・local-path の空き 15%/5%）と証明書（cert-manager の ServiceMonitor、Ready でない・残り14日・metrics が取れない）を足した。閾値 0.999 の一時ルールで、発火して Alertmanager に届くことを確かめた。Flux の失敗は M2-2 の通知で扱う）
  - 手順: kube-prometheus-stack の既定ルールのうち、シングルノードで鳴り続けるもの（etcd のメンバー数、コントロールプレーンの冗長など）を止める → 足すもの: ディスクの残り（local-path・EPHEMERAL）、証明書の期限（cert-manager）、Flux の失敗、NVMe のエラー（ノードのログから、M3 以降）。
  - 完了: 平常時に鳴っているアラートが 0。ディスクの閾値を一時的に下げて鳴ることを確かめる。
- [x] **M2-4 etcd の定期バックアップ**（2026-12-01: `scripts/register-backup-task.ps1` で毎日 21:00 に登録（管理者は不要、PC が止まっていたら次に起きたときに動く）。手で1回動かし、結果 0 とファイルを確かめた。イベントログにはソースの登録（管理者）が要るので、`backup\backup.log` の ERROR の行と、タスクの「前回の実行結果」で失敗が分かるようにした。「3日続けて増える」は 2026-12-04 に確かめる）
  - 手順: 手順10 のスクリプトを Windows のタスクスケジューラに登録（毎日、PC が起きている時間）。失敗したらイベントログに残す。
  - 完了: 3日続けてファイルが増え、古いものが消えている。
- [ ] **M2-5 名前解決をルーターへ**
  - 手順: ルーターが「ローカル DNS の登録」に対応しているか確かめる → できれば `*.home.arpa → 192.168.210.240` を登録し、hosts の行を消す。できなければ hosts のまま（理由を architecture.md に書く）。
  - 完了: スマホ（家の Wi-Fi）からも `https://grafana.home.arpa` が開ける（CA は別途入れる）。

### M3 観測

- [ ] **M3-1 Alloy とログ基盤**
  - ねらい: ログの集め方（DaemonSet でノードのログを読む）と、ラベル設計（カーディナリティ）。
  - 手順: Loki（単一バイナリ、保存は local-path、保持期間と容量の上限を決める）→ Alloy（Pod のログと Talos のログ）→ Grafana のデータソース。
  - 完了: Grafana の Explore で、namespace を選んで Pod のログが出る。Talos の `kernel` のログも見える。
- [ ] **M3-2 VictoriaLogs との比較**（期限: 2週間）
  - 手順: 同じログを VictoriaLogs にも送る → 検索の速さ・メモリ・ディスク・書き味を表にする → 片方を消す。
  - 完了: 比較表を Wiki に残し、architecture.md の決定事項を更新。
- [ ] **M3-3 トレース（OBI ＋ Tempo）**
  - ねらい: 分散トレースの基本（スパン・トレース ID）と、eBPF でコードを変えずに計装する仕組み。
  - 手順: Tempo（単一バイナリ）→ OBI を DaemonSet で入れ、サンプルアプリを対象に → Alloy 経由で Tempo へ。
  - 完了: サンプルアプリへのリクエストのトレースが Grafana で見え、ログからトレースへ飛べる。
- [ ] **M3-4 ダッシュボードを Git で管理**
  - 手順: Cilium/Hubble・Flux・cert-manager のメトリクスを有効化 → 定番ダッシュボードを ConfigMap で置く。Hubble UI を Gateway で公開するか決める。
  - 完了: Grafana を消して作り直しても、ダッシュボードが戻る。

### M4 セキュリティとポリシー

- [ ] **M4-1 Pod Security の段階を揃える**
  - 手順: 全 namespace に `pod-security.kubernetes.io/enforce` を明示（アプリは `restricted`、例外は理由をコメントに）。
  - 完了: `restricted` の namespace に特権 Pod を apply すると拒否される。
- [ ] **M4-2 NetworkPolicy（既定拒否）**
  - ねらい: Cilium のポリシーと Hubble で、通信を見ながら許可を足すやり方。
  - 手順: アプリの namespace から順に既定拒否 → Hubble で落ちた通信を確かめて許可を足す（DNS、Gateway から、Prometheus から）→ 基盤の namespace は最後。
  - 完了: サンプルアプリが動き、別の namespace の Pod からサンプルアプリへ直接つなぐと拒否される（Hubble で `DROPPED` が見える）。
- [ ] **M4-3 VAP / MAP**
  - 手順: VAP で「`latest` タグ禁止」「resources の requests 必須」、MAP で「既定のラベルを足す」。まず `Audit` で様子を見てから `Deny`。
  - 完了: 違反するマニフェストが拒否され、理由のメッセージが出る。
- [ ] **M4-4 Kyverno**
  - 手順: Kyverno を入れ、VAP では書きにくいもの（namespace を作ると既定拒否の NetworkPolicy を自動で作る、イメージの署名の検証）を書く。VAP と Kyverno の使い分けを Wiki にまとめる。
  - 完了: 新しい namespace を作ると NetworkPolicy が自動でできる。
- [ ] **M4-5 Trivy Operator**
  - 手順: 版はダイジェストで固定して入れる → 脆弱性と設定の報告を Grafana で見る。
  - 完了: 重大度 Critical の一覧が見え、1件以上を版上げで消せた。
- [ ] **M4-6 Tetragon（任意）**
  - 完了: Pod の中でシェルが起動したら記録が残る。

### M5 データとバックアップ

- [ ] **M5-0 バックアップ先を決めて用意する**
  - 置き場: **この Windows PC 上の S3 互換サーバー**（2026-11-30 決定）。ソフトは Garage などを比べて決める（Windows で動くか、常駐のさせ方、保守の状況）。PC が寝ている間はバックアップが取れないので、スケジュールは PC が起きている時間に合わせる。
  - 完了: E2 の Pod から S3 の API でファイルを置いて読める（Windows のファイアウォールの許可を含む）。鍵は SOPS でリポジトリへ。
- [ ] **M5-1 CloudNativePG**
  - ねらい: オペレーターが DB の作成・フェイルオーバー・バックアップを肩代わりする仕組み。
  - 手順: オペレーター → `Cluster`（インスタンス1つ）→ バックアップ（Barman Cloud のプラグイン）→ DB を使うアプリを1つ（候補は M5 開始時に決める）。
  - 完了: 定期バックアップが S3 にでき、別名のクラスタとして時点を指定して復元できる。
- [ ] **M5-2 Velero**
  - 手順: Velero（Kopia でファイル単位）→ サンプルアプリの namespace を毎日バックアップ。
  - 完了: namespace を消して、Velero から戻すとメモが残っている。
- [ ] **M5-3 作り直し訓練（データ込み）**
  - 完了: `talosctl reset` から作り直し、Velero と CNPG から戻してアプリのデータが揃う。かかった時間を runbook に書く。

### M6 家の外から

- [ ] **M6-1 Tailscale Operator**
  - ねらい: ポートを開けずに入る仕組み（WireGuard、ACL）と、API サーバーのプロキシ。
  - 手順: Tailscale の OAuth クライアント（SOPS）→ Operator → Grafana とサンプルアプリを Tailscale の Ingress で出す → kubectl を API サーバーのプロキシ経由に。ACL は自分の端末だけ。
  - 完了: スマホのテザリング（家の外）から Grafana が開け、kubectl が通る。ルーターのポート開放は 0。

### M7 新機能の実験（`kubernetes/apps/lab/`、終わったら消す）

各実験は「動かす → 何が起きたかを Wiki に書く → 消す」。1回 1〜2 時間。

- [ ] in-place の Pod のリソース変更（1.35 GA）: Pod を作り直さずに CPU・メモリを変え、`resizePolicy` の違いを見る。
- [ ] user namespaces（1.36 GA）: `hostUsers: false` の Pod を動かす。Talos 側の対応（必要な設定）を先に確かめる。
- [ ] HPA の 0 台への縮小（1.37 Beta）: 機能ゲートの要否を確かめて試す。
- [ ] Gateway API 1.6: ListenerSets で namespace ごとにリスナーを足す、TCPRoute、ExternalAuth（Cilium 1.20）。
- [ ] Flux の OCI: HelmRelease で OCIRepository をその場で宣言する書き方に、OCI で配られているチャートを1つ移す。
- [ ] Flux Operator と ResourceSet（任意）: 今の bootstrap 方式との違いを理解する。
- [ ] DRA（任意）: GPU が無いので、例示用のドライバーで仕組みだけ見る。

### M8 AI × Kubernetes

- [ ] **M8-1 k8s 用 MCP サーバー（読み取り専用）**
  - 手順: 読み取り専用の ServiceAccount と kubeconfig を作る（Secret の読み取りは外す）→ Claude Code から MCP サーバーとして使う（このリポジトリの `.mcp.json`。導入前に中身と `uvx mcp-scan@latest` で点検）。
  - 完了: Claude に「失敗している Pod は？」と聞いて、書き込みなしで答えが返る。書き込みを試すと拒否される。
- [ ] **M8-2 kagent**
  - 完了: クラスタ内のエージェントに簡単な調査（イベントの要約）をさせられる。使う LLM の鍵は SOPS。
- [ ] **M8-3 Ollama（CPU・任意）**
  - 手順: 3B 前後の小さいモデルを CPU で。メモリの上限を必ず付ける。
  - 完了: 応答速度とメモリを測って Wiki に残す（実用かどうかの判断材料）。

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
| 外から | https://tailscale.com/docs/kubernetes-operator |
| AI | https://www.cncf.io/projects/kagent/ 、https://github.com/containers/kubernetes-mcp-server |

## 出典と確かさ

2026-11-30 に Web で調べた。Kubernetes のリリース一覧・1.36/1.37 のブログ・Flux 2.10 のブログは本文を確認。それ以外は検索結果の要約に頼った部分があるため、各マイルストーンを始めるときに確かめ直す。特に未確認だったもの: Kubernetes 1.38 のリリース日、VolSync の現状、Tetragon の最新版、Ollama が Vega 8 で GPU を使えるか。

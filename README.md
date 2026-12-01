# talos-homelab

[![validate](https://github.com/fukui-yuto/talos-homelab/actions/workflows/validate.yml/badge.svg)](https://github.com/fukui-yuto/talos-homelab/actions/workflows/validate.yml)
[![secret-scan](https://github.com/fukui-yuto/talos-homelab/actions/workflows/secret-scan.yml/badge.svg)](https://github.com/fukui-yuto/talos-homelab/actions/workflows/secret-scan.yml)

ミニPC 1台に [Talos Linux](https://www.talos.dev/) を入れて Kubernetes を動かす、学習用ホームラボの構成リポジトリです。**SSH もシェルも無い OS を、全部 Git で宣言して動かし、壊して作り直せる**ことを、実機で確かめています。

- **GitOps**: Flux がこのリポジトリを見てクラスタに反映（秘密は SOPS）。Renovate が版の更新を PR にします。
- **観測の3本柱**: メトリクス（Prometheus・Grafana）、ログ（Alloy・Loki）、トレース（OBI・Tempo）。Grafana の1画面からたどれます。
- **多層の守り**: Pod Security、既定拒否の NetworkPolicy、VAP/MAP、Kyverno、Trivy Operator、Tetragon。
- **バックアップと時点復元**: CloudNativePG（DB の時点指定の復元）と Velero（PVC）を、この PC 上の S3 へ。etcd のスナップショットも毎日取っています。
- **AI 連携**: 読み取り専用の MCP サーバーで、Claude からクラスタを調べられます。CPU の Ollama も測りました。
- **作り直し**: ノードを消してから全部が元どおりに動くまで約20分。アプリのデータ（PVC と PostgreSQL）も S3 から戻ることを通しで確かめた（M5-3、データ込みで約20分半）。

> **初めての人へ**: Kubernetes は、コンテナのアプリを「こう動いていてほしい」と書いた状態に保つ仕組みです。このリポジトリでは、その書いた内容をすべて Git に置き、クラスタの中の Flux が自動で反映します（GitOps）。
> 読む順番、自分の環境で動かすときに替える値は [docs/getting-started.md](docs/getting-started.md) に、知らない言葉は [docs/glossary.md](docs/glossary.md)（用語集）にまとめています。

## 全体像

```mermaid
flowchart LR
  subgraph PC["Windows PC（操作端末・192.168.210.81）"]
    tc["talosctl / kubectl / flux"]
    ai["Claude Code<br/>（MCP・読み取り専用）"]
    s3["S3（rclone serve s3）<br/>＋ python の TCP 中継"]
    bk["etcd スナップショット"]
  end
  gh[("GitHub<br/>このリポジトリ・Renovate")]
  subgraph E2["BOSGAME E2 — Talos Linux 1.14（シングルノード）"]
    direction TB
    flux["Flux<br/>（読み取り専用 Deploy Key、SOPS 復号）"]
    subgraph infra["基盤"]
      cilium["Cilium<br/>kube-proxy なし・LB-IPAM・L2"]
      gw["Gateway API<br/>*.home.arpa :443"]
      cm["cert-manager<br/>自己署名 CA"]
      dns["CoreDNS<br/>LAN 向け DNS"]
    end
    subgraph obs["観測"]
      prom["Prometheus・Alertmanager・Grafana"]
      loki["Alloy → Loki（ログ）"]
      tempo["OBI（eBPF）→ Tempo（トレース）"]
    end
    subgraph sec["守り"]
      pol["Pod Security・NetworkPolicy<br/>VAP/MAP・Kyverno"]
      trivy["Trivy Operator・Tetragon"]
    end
    subgraph data["データ"]
      cnpg["CloudNativePG<br/>gatus-db"]
      velero["Velero<br/>（Kopia）"]
    end
    app["アプリ<br/>sample・Gatus・Ollama"]
  end
  browser["LAN のブラウザ・スマホ"]

  tc -- "machine config（API のみ、SSH なし）" --> E2
  tc -- "git push" --> gh
  gh -- "pull（1分ごと）" --> flux
  flux --> infra & obs & sec & data & app
  browser -- "名前を引く" --> dns
  browser -- "https://grafana.home.arpa など" --> gw
  gw --> prom & app
  cm -. "ワイルドカード証明書" .-> gw
  cnpg -- "毎日 20:00・WAL" --> s3
  velero -- "毎日 20:30" --> s3
  E2 -. "talosctl etcd snapshot" .-> bk
  ai -- "読み取り専用の kubeconfig（7日で失効）" --> E2
```

![Grafana のクラスタ全体のダッシュボード](docs/images/grafana-cluster.png)

自作のダッシュボード「ホームラボ概要」（Git で配る。Flux の未同期・Ready でない Pod・発火中のアラートが空なら問題なし）:

![ホームラボ概要のダッシュボード](docs/images/grafana-homelab.png)

アプリを書き換えずに eBPF（OBI）で取ったトレース。Gatus の API 1回の中で、PostgreSQL への SQL がどう並ぶかが見える:

![Gatus のトレース（HTTP と SQL）](docs/images/grafana-trace.png)

## 見どころ（実機で起きた問題と解き方）

| 問題 | 原因 | 解き方 | 記録 |
|---|---|---|---|
| etcd が Preparing のまま進まず、XFS が壊れる | Crucial P2（NVMe）が WRITE_ZEROES でタイムアウトする | Image Factory の schematic にカーネル引数を足したイメージで入れ直した | [Wiki](.claude/wiki/patterns/crucial-p2-write-zeroes.md) |
| USB メモリなしで OS を入れ替えたい | Talos はメンテナンスモードで起動する必要がある | 既存の Linux から Talos の kernel/initramfs を kexec で起動した | [Wiki](.claude/wiki/patterns/kexec-remote-install.md) |
| 作り直したら起動しない・ノードを見失う | 素の `talosctl reset` はブート領域まで消す。STATE を消すと固定 IP の設定も消える | 消すパーティションをラベルで指定し、DHCP の IP をポート 50000 で探す | [runbook 5](docs/runbook.md#5-作り直すゼロから同じ状態へ-2026-12-01-データ込み約20分半) |
| Flux の Deploy Key が PAT の失効で止まる心配 | `flux bootstrap github` の Deploy Key は PAT にひもづく | 自前の SSH 鍵を読み取り専用の Deploy Key にし、PAT を使わずに入れ直す方式にした | [runbook 5.1](docs/runbook.md#51-flux-を入れ直す-2026-11-30pat-なし) |
| metrics-server に `--kubelet-insecure-tls` を使いたくない | kubelet の証明書が自己署名 | `serverTLSBootstrap` と CSR の自動承認で、kubelet の証明書をクラスタの CA で発行した | [talos/patches/common.yaml](talos/patches/common.yaml) |
| Flux の段が全部 Reconciliation in progress のまま止まる | kustomization が GitHub の外部マニフェストを毎回取りに行き、取得が固まった | 外部マニフェストを `vendor/` に取り込み（`scripts/vendor-remote.sh`）、版の更新は Renovate、取り込み忘れは CI が落とす | [Wiki](.claude/wiki/patterns/flux-remote-resource-hang.md) |
| バックアップ先の S3 を、管理者権限なしで Windows のファイアウォール越しに公開したい | 新しい exe が 0.0.0.0 で待ち受けると許可画面が出て通らない | rclone は 127.0.0.1 だけで待ち受け、既存の許可がある python の TCP 中継（`scripts/tcp-relay.py`）が受けて渡す | [Wiki](.claude/wiki/raw/2026-12-01-data.md) |
| Velero を取ってもデータが空 | local-path の PV は hostPath 型で、Kopia が黙って飛ばす | StorageClass を `defaultVolumeType: local` にし、`podvolumebackups` が1件以上あることで確かめる | [Wiki](.claude/wiki/raw/2026-12-01-data.md) |
| Kyverno 1.20 で ClusterPolicy が作れない | 1.20 は旧形式の `kyverno.io/v1` ポリシーの作成を拒否する | `GeneratingPolicy`・`ImageValidatingPolicy`（`policies.kyverno.io/v1`）で書き直した | [Wiki](.claude/wiki/patterns/vap-vs-kyverno.md) |
| CoreDNS が起動直後に `operation not permitted` で落ちる | 公式イメージのバイナリがファイルケイパビリティを持ち、drop ALL では起動できない | restricted で許される `NET_BIND_SERVICE` だけを add し、1053 で待ち受けて Service が 53 に見せた | [Wiki](.claude/wiki/raw/2026-12-01-ops.md) |
| busybox の httpd のトレースが取れない | リクエストごとに fork する作りで、eBPF の OBI がスパンを作れない | 常駐の HTTP サーバー＋ PostgreSQL の Gatus を対象にして、`GET /health` と `SELECT`/`INSERT` のトレースを確認 | [Wiki](.claude/wiki/raw/2026-12-01-observability.md) |
| Tetragon が `kubectl exec` のシェルを記録しない | kprobe の TracingPolicy には出ず、`process_exec` のイベントに出る | 記録の見る場所を分け、メモリ上限も 256Mi では OOMKilled なので 384Mi に | [Wiki](.claude/wiki/raw/2026-12-01-security.md) |
| ListenerSet が `Accepted=False（NotAllowed）` | Gateway の `allowedListeners`（既定は何も許可しない）が無い | Gateway に許可を足す。実験後は Flux が消さないので明示的に戻す | [Wiki](.claude/wiki/patterns/gateway-listenerset-experiment.md) |
| `hostUsers: false` の Pod が「no space left on device」 | Talos の既定の sysctl `user.max_user_namespaces=0` | `SysctlConfig` のパッチを足し、再起動なしで適用 | [Wiki](.claude/wiki/patterns/talos-user-namespaces-sysctl.md) |
| kagent に調査を頼んだら1質問に4〜8分かかり、答えも浅い | CPU の 4B モデルでは、エージェントのプロンプトとツール呼び出しに耐えない | 実測して**外した**（kagent と内蔵 PostgreSQL ごと削除。Trivy の Critical も1件消えた） | [Wiki](.claude/wiki/patterns/kagent-small-model.md) |

ほかにも、壊して確かめた運用の手順があります。

- etcd をスナップショットから復元する（約6分）: [runbook 4.2](docs/runbook.md#42-etcd-から復元する-2026-11-30)
- DB の時点指定の復元と、Velero で namespace ごと戻す: [runbook 9](docs/runbook.md#9-データとバックアップm5)
- PVC のデータが Pod を消しても残ることを確かめる: [サンプルアプリ](kubernetes/apps/sample/app.yaml)

## 技術の比較と選んだ理由

「両方試して、実測して、片方を選ぶ」を基本にしています。

| 比べたもの | 結果と選んだ理由 | 記録 |
|---|---|---|
| Loki と VictoriaLogs | 同じ約12.8万行で実測。検索（81ms 対 38ms など）・ディスク（18MB 対 6.8MB）は VictoriaLogs が勝つが、差は数十〜200ms。**Loki を採用**: Grafana にプラグイン無しで繋がり、ログ→トレース（derivedFields）が標準で書ける。VictoriaLogs は削除 | [Wiki](.claude/wiki/patterns/loki-vs-victorialogs.md) |
| VAP/MAP と Kyverno | **併用**。1つのリクエストの中身だけで決まる検証・変更（`latest` 禁止・requests 必須・既定ラベル）は API サーバー内で動き止まらない VAP/MAP。namespace を作ると既定拒否を生成する・署名を検証する、は Kyverno | [Wiki](.claude/wiki/patterns/vap-vs-kyverno.md) |
| バックアップ先の S3 | **`rclone serve s3`**。Garage は Windows の公式バイナリが無く、MinIO のコミュニティ版は 2025-10 から更新が止まっている。rclone は公式の Windows バイナリがあり保守も活発 | [Wiki](.claude/wiki/raw/2026-12-01-data.md) |
| k8s 用の MCP サーバー | **containers/kubernetes-mcp-server**。TOML で `read_only` と Secret 禁止にでき、npm の provenance 付きで postinstall なし。Flux159 版は削除だけ止められ、kagent-tools はツールサーバー自体が apply・exec を持つので見送り | [Wiki](.claude/wiki/raw/2026-12-01-ai.md) |
| Renovate の動かし方 | **GitHub Actions で自前実行**（App を入れない）。`GITHUB_TOKEN` の PR では他の workflow が自動で走らない点に注意 | [runbook 10.3](docs/runbook.md#103-renovate) |

## Kubernetes 1.37 の新機能の実験（M7）

`kubernetes/apps/lab/` に置いて動かし、結果を Wiki に書いて、クラスタからは消しました。

| 実験 | 結果 | 学んだこと |
|---|---|---|
| in-place の Pod のリソース変更（1.35 GA） | 動いた | CPU は再起動なしで cgroup が変わる。メモリは `RestartContainer` で再起動。ノードを超える要求は admission で即拒否 |
| user namespaces（1.36 GA） | Talos のパッチが要った | sysctl が既定 0。`SysctlConfig` を足して再起動なしで解決。Pod 内の uid_map が高い番号に分離される |
| Gateway API 1.6（ListenerSet・TCPRoute） | 両方動いた（Cilium 1.20.5） | ListenerSet は Gateway の `allowedListeners` が先に要る。ワイルドカード証明書は2段のホスト名に合わない。ExternalAuth は experimental チャネルにしか無いので見送った |
| Flux の OCI（`OCIRepository` ＋ `chartRef`） | 約45秒で動いた | HelmRepository と HelmChart が不要になり、リビジョンにダイジェストが入る。版の範囲指定は使えない。本番の cert-manager と kube-prometheus-stack も移行済み |
| DRA（`dra-example-driver`） | 動いた | 偽の GPU を ResourceClaim で割り当てて Pod から見えた。後始末で ResourceSlice を手で消す必要があった |
| Flux Operator・ResourceSet（0.63.1） | 動いた（FluxInstance は作らず ResourceSet だけ） | 既存の Flux に干渉しない（CRD は `fluxcd.controlplane.io` の4つだけ）。inputs 2件から Namespace と ConfigMap を生成し、input を消すと prune、ResourceSet を消すと全部 prune。詳細は [Wiki](.claude/wiki/patterns/flux-operator-resourceset.md) |

詳細は [Wiki](.claude/wiki/raw/2026-12-01-lab.md)。

## CPU だけの Ollama の実測（M8）

| モデル（4bit） | 生成の速さ | Pod のメモリ（最大） | 判断 |
|---|---|---|---|
| qwen3:4b-instruct-2507 | 6〜8 トークン/秒 | 4.1GiB | 手で対話するなら使える（200 トークンで20〜25秒）。日本語は浅い |
| llama3.2:3b | 約 9.5 トークン/秒 | 3.0GiB | 速いが日本語が崩れる箇所があった |

エージェント（kagent）の用途は実用にならず、試して外しました（[Wiki](.claude/wiki/patterns/ollama-cpu-e2.md)）。

## 機材と構成

| 項目 | 内容 |
|---|---|
| 本体 | BOSGAME E2（Ryzen 5 3550H 4コア8スレッド、メモリ 32GB、NVMe 1TB）。詳しくは [docs/hardware.md](docs/hardware.md) |
| 構成 | シングルノード（コントロールプレーン兼ワーカー）、固定 IP `192.168.210.13` |
| 基盤 | Talos 1.14 / Kubernetes 1.37 / Cilium（kube-proxy なし、LB-IPAM、Gateway API）/ Flux ＋ SOPS / cert-manager / local-path |
| 観測 | kube-prometheus-stack / Alloy・Loki / OBI・Tempo / Headlamp（Flux プラグイン） |
| 守り | VAP/MAP・Kyverno・Trivy Operator・Tetragon・既定拒否の NetworkPolicy |
| データ | CloudNativePG・Velero・この PC 上の S3 |
| 入口 | `https://*.home.arpa`（Gateway `192.168.210.240`、自己署名 CA、LAN 向け DNS は `192.168.210.241`）。家の LAN 内だけ |

メモリの上限は、実測の最大のおよそ2倍で全コンポーネントに付け、PriorityClass（基盤 `homelab-infra` > アプリ `homelab-apps`）で追い出しの順番も決めています（[architecture 4.9](docs/architecture.md#49-priorityclass-と資源の方針)）。

## ドキュメント

| 文書 | 内容 |
|---|---|
| [docs/getting-started.md](docs/getting-started.md) | **最初に読む**。読む順番、用意するもの、自分の環境で動かすときに替える値 |
| [docs/glossary.md](docs/glossary.md) | 用語集（Talos・Flux・SOPS・VAP/MAP・OBI など） |
| [docs/architecture.md](docs/architecture.md) | **最終構成の仕様**（Flux の段の図、名前空間、観測・守り・バックアップの構成、決定事項、版の一覧） |
| [docs/roadmap.md](docs/roadmap.md) | 学ぶこと（2026年の動向）と、各作業の結果・完了の条件（外したもの・未完了も正直に書いてある） |
| [docs/design.md](docs/design.md) | マイルストーン1（基盤）の仕様と実装の手順 |
| [docs/runbook.md](docs/runbook.md) | 運用の手順（電源、変更、版上げ、バックアップと復元、作り直し、DNS・通知・Renovate・MCP、困ったとき） |
| [docs/hardware.md](docs/hardware.md) | 機材の調査結果と NVMe の不具合への対策 |
| [talos/README.md](talos/README.md) | 操作 PC のツールと版、Image Factory、SOPS、設定の生成と適用 |
| [kubernetes/README.md](kubernetes/README.md) | Flux の段の分け方と、部品を足すときの決まり |
| [.claude/wiki/index.md](.claude/wiki/index.md) | 作業で起きた問題・原因・対処の記録 |

## ディレクトリ

```
docs/                       はじめに・用語集・仕様・ロードマップ・手順書・機材メモ
talos/                      Image Factory のスキーマ、machine config のパッチ、暗号化した秘密
kubernetes/clusters/        Flux の入口（段ごとの Kustomization）
kubernetes/infrastructure/  CNI・ストレージ・証明書・Gateway など基盤
kubernetes/monitoring/      メトリクス・Headlamp・アラート・ダッシュボード
kubernetes/observability/   ログ・トレース（Alloy・Loki・Tempo・OBI）
kubernetes/security/        ポリシーと脆弱性・実行時の監視
kubernetes/data/            CloudNativePG・Velero・Gatus
kubernetes/platform/        LAN 向け DNS・通知
kubernetes/ai/              Ollama・MCP 用の読み取り専用の権限
kubernetes/apps/            アプリケーション（sample）と実験（lab、Flux の対象外）
scripts/                    この PC から使うスクリプト（電源操作、設定の生成、バックアップ、S3 サーバー、検査）
```

## 秘密情報の扱い

このリポジトリは公開しています。`talosctl gen secrets` / `gen config` で作られる
`secrets.yaml`・`controlplane.yaml`・`worker.yaml`・`talosconfig`・`kubeconfig` は
`.gitignore` で除外しており、コミットしません。リポジトリに置く秘密は SOPS（age）で
暗号化したもの（`*.sops.yaml`）だけです。

外部の SaaS のトークンやパスワードが入らないよう、次の段で止めています
（ラボ内の IP アドレスなどは公開して問題ない前提です）。

| 段 | 仕組み | 止めるもの |
|---|---|---|
| コミット前 | `.githooks/pre-commit` → `scripts/check-secrets.sh` | 秘密のファイル名・平文の `kind: Secret`・未暗号化の `*.sops.yaml`・Talos の生成設定・秘密鍵・gitleaks（`.gitleaks.toml`） |
| push 前 | `.githooks/pre-push` | 送るコミットすべてに同じ検査（フックを飛ばしたコミットも止める） |
| GitHub Actions | `.github/workflows/secret-scan.yml` | 全履歴に同じ検査（push・PR・毎週） |
| GitHub | secret scanning と push protection | 既知の SaaS トークンを含む push を GitHub 側で拒否 |

マニフェストは `.github/workflows/validate.yml` で、Flux の各入口を `kustomize build` して `kubeconform`（strict、CRD は CRDs-catalog のスキーマ）で検査しています。手元では `bash scripts/validate-manifests.sh` で同じ検査ができます。

クローンしたら `pwsh scripts/setup-hooks.ps1` でフックを有効にしてください（gitleaks が必要）。

## 進み具合

マイルストーン1（基盤。手順は [docs/design.md](docs/design.md#実装の手順小さく分けた順番)）:

1. [x] 操作 PC の準備（ツール・age 鍵・`.sops.yaml`）
2. [x] 実機の確認（kexec でメンテナンスモードを起動）
3. [x] 秘密と設定（SOPS で暗号化、パッチ）
4. [x] インストールとブートストラップ（NVMe の不具合をカーネル引数で回避）
5. [x] Cilium（kube-proxy なし）
6. [x] Flux（Deploy Key、SOPS 復号）
7. [x] 基盤（local-path・cert-manager・LB・Gateway・metrics-server）
8. [x] 監視（kube-prometheus-stack・Grafana）
9. [x] サンプルアプリ
10. [x] etcd バックアップと復元（`scripts/etcd-backup.ps1`、復元は約6分）
11. [x] 仕上げ（作り直し訓練: reset から全部 Ready まで約20分、Flux は PAT なしの Deploy Key）

その先（[docs/roadmap.md](docs/roadmap.md) と同じ内容。2026-12-01 時点）:

- [x] **M2 運用の自動化**: Renovate（Actions で自前実行、PR のマージから Flux の反映まで確認）・通知・基本のアラート・etcd の定期バックアップ・LAN 向け DNS
- [x] **M3 観測**: Alloy＋Loki（VictoriaLogs と比べて採用）、OBI＋Tempo（対象は Gatus）、ダッシュボードを Git で管理
- [x] **M4 セキュリティ**: Pod Security、既定拒否、VAP/MAP、Kyverno、Trivy Operator（Critical 1件は修正版待ち）、Tetragon
- [x] **M5 データとバックアップ**: S3（PC）・CloudNativePG（時点復元）・Velero・データ込みの作り直し訓練（約20分半）
- [x] **M7 新機能の実験**: 6件（Flux Operator の ResourceSet を含む）を実施して消した。ExternalAuth は experimental チャネルのため見送り
- [x] **M8 AI × Kubernetes**: MCP（読み取り専用）と Ollama は完了。kagent は試して外した

## ライセンス

[MIT](LICENSE)

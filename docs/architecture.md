# 仕様: talos-homelab の最終構成（到達目標）

> [design.md](design.md) はマイルストーン1（基盤）の仕様。この文書は、そのあとのマイルストーン2〜8まで進めたときの**最終形**を決める。
> 進める順番と細かい手順は [roadmap.md](roadmap.md)、日々の操作は [runbook.md](runbook.md) に書く。
> 版や設定項目は書いた時点（2026-11-30）の調べ。導入するときに公式ドキュメント（context7）で確かめ直す。

## 1. 目的と方針

- 目的は**学習・検証**。Kubernetes と周辺技術の「今の標準」を、1台のミニPCで一通り手で動かして理解する。稼働率は問わない。
- 方針:
  1. **全部 Git で宣言する**。手で入れるのは「Talos の初回」「Cilium の初回」「Flux の bootstrap」「秘密鍵」だけ（鶏と卵の部分）。
  2. **いつでも作り直せる**。`talosctl reset` から runbook どおりに 1 時間以内で同じ状態へ戻せることを、定期的に試す。
  3. **公開リポジトリのまま安全に**。平文の秘密は置かない。外からの入口は開けない（入るなら Tailscale 経由）。
  4. **部品は少なく、標準寄りに**。同じ役割の部品を2つ入れない（例: Cilium があるので MetalLB・ingress-nginx・kube-proxy は入れない）。比較のために入れるときは期限を決めて片方を消す。
  5. **版は自動で追う**。Renovate が PR を出し、人が読んでマージする。

## 2. 完成の基準

次をすべて満たしたら「最終構成に到達」とする。

| # | 基準 | 確かめ方 |
|---|---|---|
| 1 | マイルストーン1の基準（[design.md](design.md#目的成功の基準)）をすべて満たす | design.md の検証コマンド |
| 2 | 版の更新が Renovate の PR で届き、マージすると Flux が反映する | Renovate の PR を1つマージして `flux get helmreleases -A` |
| 3 | 異常が起きると通知が届く（Flux の失敗、Alertmanager のアラート） | わざと壊したマニフェストを push して通知を確認 |
| 4 | メトリクス・ログ・トレースが Grafana の1画面からたどれる | Grafana の Explore で、同じ時刻のメトリクス→ログ→トレース |
| 5 | 全 namespace に既定拒否の NetworkPolicy と Pod Security の段階があり、ポリシー違反のマニフェストは入らない | 違反する Pod を apply して拒否されること |
| 6 | PVC と DB のバックアップがノードの外にあり、別のクラスタ（作り直したクラスタ）に戻せる | 作り直し訓練で Velero と CNPG の復元が通る |
| 7 | 家の外から Tailscale 経由で Grafana と kubectl が使え、ルーターのポートは1つも開けていない | スマホのテザリングから接続 |
| 8 | `talosctl reset` から runbook どおりに作り直して、1〜7 が戻る（目安 1 時間以内） | 作り直し訓練の記録（runbook 5章） |
| 9 | リポジトリに平文の秘密がない | `gitleaks git --no-banner` |

## 3. 全体図

### 3.1 外とのつながり

```mermaid
%%{init: {"theme": "base", "themeVariables": {"fontSize": "15px", "primaryTextColor": "#1e293b", "textColor": "#1e293b", "lineColor": "#64748b", "edgeLabelBackground": "#ffffff", "clusterBkg": "#f8fafc", "clusterBorder": "#cbd5e1", "titleColor": "#334155"}, "flowchart": {"curve": "basis", "padding": 14, "nodeSpacing": 28, "rankSpacing": 70, "htmlLabels": true, "wrappingWidth": 420}}}%%
flowchart LR
  subgraph home["🏠 家の LAN"]
    direction TB
    browser["🌐 ブラウザ"]
    tools["💻 Windows PC<br/>talosctl・kubectl・flux"]
    snap["💾 Windows PC<br/>etcd スナップショット"]
    s3["🗄️ Windows PC<br/>S3 互換サーバー"]
  end

  subgraph E2["🖥️ E2　192.168.210.13"]
    direction TB
    gw["🚪 Gateway homelab<br/>192.168.210.240"]
    api["⚙️ Talos API・k8s API"]
    bk["📦 Velero・CloudNativePG"]
    flux["🔄 Flux"]
    alert["🔔 Alertmanager"]
    ts["🔐 Tailscale Operator"]
  end

  subgraph cloud["☁️ インターネット"]
    direction TB
    gh["🐙 GitHub<br/>talos-homelab（公開）"]
    renovate["🤖 Renovate"]
    discord["💬 Discord"]
    phone["📱 スマホなど（家の外）"]
  end

  browser -- "https://*.home.arpa" --> gw
  tools -- "操作" --> api
  snap -. "スナップショット" .- api
  s3 -. "バックアップ" .- bk
  flux -- "pull（読み取り専用の鍵）" --> gh
  gh -. "版更新の PR" .- renovate
  alert -- "アラート" --> discord
  flux -- "失敗の通知" --> discord
  ts -. "Tailscale" .- phone

  classDef ext fill:#f1f5f9,stroke:#64748b,stroke-width:1.5px,color:#1e293b
  classDef pc fill:#e0e7ff,stroke:#4f46e5,stroke-width:1.5px,color:#1e1b4b
  classDef base fill:#ccfbf1,stroke:#0f766e,stroke-width:1.5px,color:#134e4a
  classDef gitops fill:#ede9fe,stroke:#7c3aed,stroke-width:1.5px,color:#3b0764
  classDef entry fill:#dbeafe,stroke:#2563eb,stroke-width:1.5px,color:#172554
  classDef obs fill:#fef3c7,stroke:#d97706,stroke-width:1.5px,color:#451a03
  classDef sec fill:#fee2e2,stroke:#dc2626,stroke-width:1.5px,color:#450a0a
  classDef data fill:#dcfce7,stroke:#16a34a,stroke-width:1.5px,color:#052e16
  classDef app fill:#fce7f3,stroke:#db2777,stroke-width:1.5px,color:#500724
  classDef hw fill:#e2e8f0,stroke:#475569,stroke-width:1.5px,color:#0f172a
  class browser,tools,snap,s3 pc
  class gw,ts entry
  class api base
  class flux gitops
  class bk data
  class alert obs
  class gh,renovate,discord,phone ext
  style home fill:#f5f7ff,stroke:#a5b4fc,stroke-width:1.5px,color:#312e81
  style E2 fill:#f8fafc,stroke:#94a3b8,stroke-width:2px,color:#0f172a
  style cloud fill:#f8fafc,stroke:#cbd5e1,stroke-width:1.5px,stroke-dasharray:5 4,color:#334155
```

実線の矢印は通信を始める向き。点線は、保存先やあとから入ってくるもの（スナップショット・バックアップ・版更新の PR・家の外からの接続）とのつながり。

### 3.2 E2 の中の層

下の層の上に上の層が乗る。上から順に「使う側 → 支える側」。

```mermaid
%%{init: {"theme": "base", "themeVariables": {"fontSize": "15px", "primaryTextColor": "#1e293b", "textColor": "#1e293b", "lineColor": "#64748b", "edgeLabelBackground": "#ffffff", "clusterBkg": "#f8fafc", "clusterBorder": "#cbd5e1", "titleColor": "#334155"}, "flowchart": {"curve": "basis", "padding": 14, "nodeSpacing": 28, "rankSpacing": 70, "htmlLabels": true, "wrappingWidth": 420}}}%%
flowchart TB
  L7["<b>アプリ</b>　🟡 一部<br/>sample（メモ帳）・実験用（lab）・k8s MCP サーバー・kagent"]
  L6["<b>データ</b>　⚪ これから<br/>CloudNativePG（PostgreSQL）・Velero（PVC のバックアップ）"]
  L5["<b>守り</b>　🟡 一部<br/>Pod Security・VAP/MAP・Kyverno・NetworkPolicy・Trivy Operator"]
  L4["<b>観測</b>　🟡 一部<br/>Prometheus・Alertmanager・Grafana ／ Alloy・ログ基盤・Tempo・OBI"]
  L3["<b>入口</b>　🟡 一部<br/>Gateway API（Cilium）・cert-manager（自己署名 CA）・Tailscale"]
  L2["<b>GitOps</b>　🟢 導入済み<br/>Flux（SOPS で復号）・Renovate（これから）"]
  L1["<b>ネットワークと保存</b>　🟢 導入済み<br/>Cilium（kube-proxy 置換・LB-IPAM＋L2・Hubble）・local-path（約730GiB）"]
  L0["<b>OS</b>　🟢 導入済み<br/>Talos 1.14 ／ Kubernetes 1.37（Image Factory）"]
  HW["<b>機材</b>　🟢<br/>BOSGAME E2 ／ Ryzen 5 3550H ／ メモリ 32GB ／ NVMe 1TB"]

  L7 --- L6 --- L5 --- L4 --- L3 --- L2 --- L1 --- L0 --- HW

  classDef ext fill:#f1f5f9,stroke:#64748b,stroke-width:1.5px,color:#1e293b
  classDef pc fill:#e0e7ff,stroke:#4f46e5,stroke-width:1.5px,color:#1e1b4b
  classDef base fill:#ccfbf1,stroke:#0f766e,stroke-width:1.5px,color:#134e4a
  classDef gitops fill:#ede9fe,stroke:#7c3aed,stroke-width:1.5px,color:#3b0764
  classDef entry fill:#dbeafe,stroke:#2563eb,stroke-width:1.5px,color:#172554
  classDef obs fill:#fef3c7,stroke:#d97706,stroke-width:1.5px,color:#451a03
  classDef sec fill:#fee2e2,stroke:#dc2626,stroke-width:1.5px,color:#450a0a
  classDef data fill:#dcfce7,stroke:#16a34a,stroke-width:1.5px,color:#052e16
  classDef app fill:#fce7f3,stroke:#db2777,stroke-width:1.5px,color:#500724
  classDef hw fill:#e2e8f0,stroke:#475569,stroke-width:1.5px,color:#0f172a
  class L7 app
  class L6 data
  class L5 sec
  class L4 obs
  class L3 entry
  class L2 gitops
  class L1,L0 base
  class HW hw
```

色は層の役割（全体図と同じ色分け）、🟢🟡⚪ は導入の状態。項目ごとの状態は下の「各層の構成」の表。

## 4. 各層の構成

凡例: ✅ 導入済み ／ 🔜 マイルストーン1の残り ／ 🆕 これから（Mは roadmap のマイルストーン番号）

### 4.1 ハードウェアと OS

| 項目 | 構成 | 状態 |
|---|---|---|
| ノード | BOSGAME E2（Ryzen 5 3550H 4C/8T、32GB（OS から約28GB）、NVMe 1TB 1枚）。詳細は [hardware.md](hardware.md) | ✅ |
| OS | Talos Linux。Image Factory のスキーマ（`talos/schematic.yaml`）で拡張とカーネル引数を固定 | ✅ |
| 設定 | `talosctl gen config` ＋ `talos/patches/`（1.14 の `kind:` 形式のドキュメント） | ✅ |
| 電源 | Wake-on-LAN（`scripts/node.ps1`） | ✅ |
| 版の追従 | Renovate がインストーラーの版と talosctl の版を PR にする（正規表現の manager） | 🆕 M2 |
| 将来 | 2台目を足すなら別の文書で仕様を作る（この文書の範囲外） | — |

### 4.2 ネットワーク

| 項目 | 構成 | 状態 |
|---|---|---|
| ノードの IP | `192.168.210.13/24`（固定）、GW・DNS `192.168.210.254`、ホスト名 `talos-e2` | ✅ |
| CNI | Cilium（kube-proxy なし、KubePrism `localhost:7445` 経由） | ✅ |
| LoadBalancer | Cilium LB-IPAM ＋ L2 アナウンス（`eno1`）。範囲 `192.168.210.240〜249` | ✅ |
| 入口 | Gateway API（Cilium の実装）。Gateway `homelab` が `.240` で `*.home.arpa` を受け、HTTP は HTTPS へ転送 | ✅ |
| 名前解決 | 当面は Windows の hosts。ルーターの DNS に `*.home.arpa → .240` を登録できればそちらへ移す | ✅ → 🆕 M2 |
| 通信の制限 | namespace ごとに既定拒否 ＋ 必要な通信だけ許可（CiliumNetworkPolicy）。Hubble で落ちた通信を見る | 🆕 M4 |
| 家の外から | Tailscale Kubernetes Operator（Grafana などは Tailscale の Ingress、kubectl は API サーバーのプロキシ）。ルーターのポートは開けない | 🆕 M6 |
| 予約 | LB の IP: `.240` Gateway、`.241〜.249` は空き（Tailscale を使わず LAN に直接出したいもの用） | — |

### 4.3 GitOps と版管理

| 項目 | 構成 | 状態 |
|---|---|---|
| GitOps | Flux 2.10。`kubernetes/clusters/homelab/` が入口 | ✅ |
| 段の分け方 | `infrastructure`（コントローラー・CRD）→ `infrastructure-configs`（CR）→ `monitoring` と `apps`（どちらも configs に `dependsOn`） | ✅ |
| チャートの取得 | 今は HelmRepository。Flux 2.10 の OCI の書き方（`OCIRepository`）を学んだら、OCI で配っているチャートから移す | 🆕 M7 |
| 通知 | Flux の Alert/Provider（v1）で、失敗を Discord へ送る | 🆕 M2 |
| 版の更新 | Renovate（GitHub App）。Flux の HelmRelease・Kustomize の `ref`・Talos と talosctl・Gateway API の CRD を対象にする。公開から7日未満の版は待つ（`minimumReleaseAge`） | 🆕 M2 |
| 鍵 | Flux は読み取り専用の Deploy Key。PAT との関係は確かめる（[runbook.md 5.1](runbook.md#51-flux-を入れ直す-)） | ✅（要確認） |

### 4.4 秘密情報と証明書

| 項目 | 構成 | 状態 |
|---|---|---|
| 秘密 | SOPS（age）。`talos/*.sops.yaml` は全体、`kubernetes/**/*.sops.yaml` は `data`/`stringData` だけ暗号化 | ✅ |
| 鍵の置き場 | age の秘密鍵は PC（`%APPDATA%\sops\age\keys.txt`）とパスワードマネージャー。クラスタには `flux-system/sops-age` | ✅ |
| 外部の秘密管理 | 入れない（External Secrets Operator は保守体制が一時止まった経緯があり、SOPS で足りるため） | — |
| 証明書 | cert-manager の自己署名ルート CA（10年）→ ClusterIssuer `homelab-ca` → `*.home.arpa` のワイルドカード証明書 | ✅ |
| CA の配布 | PC には runbook 6.2 の手順で入れる。クラスタ内の Pod に CA を配る必要が出たら trust-manager を検討 | ✅ / 🆕 必要時 |
| 漏えい防止 | gitleaks（コミット前のフック）＋ GitHub の secret scanning | ✅ |

### 4.5 ストレージとバックアップ

| 項目 | 構成 | 状態 |
|---|---|---|
| SSD の割り方 | EPHEMERAL（`/var`）上限 200GiB、残り約730GiB をユーザーボリューム `local-path`（XFS） | ✅ |
| StorageClass | local-path-provisioner（既定）。スナップショット機能は無い | ✅ |
| etcd | `talosctl etcd snapshot` を PC に保存。M2 で Windows のタスクスケジューラで毎日取り、古いものを消す | 🔜 手順10 → 🆕 M2 |
| PVC | Velero（Kopia によるファイル単位のバックアップ）でノードの外の S3 互換ストレージへ | 🆕 M5 |
| DB | CloudNativePG の物理バックアップ（Barman Cloud プラグイン）で同じ S3 互換ストレージへ | 🆕 M5 |
| バックアップ先 | Windows PC 上の S3 互換サーバー（PC が起きている間に取る。ソフトは M5-0 で決める） | 🆕 M5 |
| 方針 | 「同じ SSD にバックアップを置かない」「戻せることを訓練で確かめるまでバックアップとは呼ばない」 | — |

### 4.6 観測（メトリクス・ログ・トレース）

| 項目 | 構成 | 状態 |
|---|---|---|
| メトリクス | kube-prometheus-stack（Prometheus 保存 10日・18GB、Alertmanager、Grafana）。Cilium・Hubble・Flux・cert-manager のメトリクスと定番ダッシュボードも入れる | ✅ 本体 / 🆕 M3 で追加 |
| ログ | Grafana Alloy（Promtail は 2026-03 に EOL）で集め、ログ基盤へ。ログ基盤は Loki（単一バイナリ）を基本にし、VictoriaLogs と比べる | 🆕 M3 |
| トレース | OpenTelemetry。アプリのコードを変えずに eBPF で計装する OBI（OpenTelemetry eBPF Instrumentation）→ Alloy → Tempo | 🆕 M3 |
| ネットワーク観測 | Hubble（UI は Gateway で公開、または port-forward） | ✅ / 🆕 M3 |
| アラート | Alertmanager → Discord。最初は「ノード・ディスク・証明書の期限・Flux の失敗・PVC の残り」に絞る | 🆕 M2 |
| 画面 | Grafana（`https://grafana.home.arpa`）。ダッシュボードは Git で管理（ConfigMap ＋ サイドカーの読み込み） | ✅ / 🆕 M3 |
| クラスタの画面 | Headlamp ＋ Flux プラグイン（`https://headlamp.home.arpa`）。ログインは期限付きの ServiceAccount トークン（閲覧用・運用用）。Headlamp 自身には権限を付けない | 🟡 |

### 4.7 セキュリティとポリシー

| 項目 | 構成 | 状態 |
|---|---|---|
| Pod Security | Talos の既定（baseline）を基本に、アプリの namespace は `restricted`。例外（local-path など）はラベルで明示 | ✅ 一部 / 🆕 M4 |
| 組み込みのポリシー | ValidatingAdmissionPolicy / MutatingAdmissionPolicy（1.36 で GA）で単純な決まり（例: `latest` タグ禁止、resources 必須）を書く | 🆕 M4 |
| Kyverno | VAP/MAP で書きにくいもの（生成・画像の署名の検証）を担当。両方を書いて使い分けを学ぶ | 🆕 M4 |
| 脆弱性 | Trivy Operator でイメージと設定を走査し、結果を Grafana で見る。2026-03 の Trivy の供給網攻撃を受け、版はダイジェストで固定する | 🆕 M4 |
| 実行時 | Tetragon（eBPF でプロセスやファイルの動きを監視）は余力があれば | 🆕 M4（任意） |
| RBAC | 人は admin（talosctl が出す kubeconfig）。AI 用の MCP サーバーは読み取り専用の ServiceAccount | 🆕 M8 |

### 4.8 アプリケーション

| 項目 | 構成 | 状態 |
|---|---|---|
| サンプルアプリ | PVC・HTTPRoute・TLS を通しで使うメモ帳（busybox の httpd と CGI、`kubernetes/apps/sample/`、`https://sample.home.arpa`） | ✅ |
| DB | CloudNativePG（PostgreSQL のオペレーター）。DB を使うアプリを1つ載せる | 🆕 M5 |
| 新機能の実験 | in-place での Pod のリソース変更、user namespaces、HPA の 0 台への縮小、Gateway API 1.6（ListenerSets・ExternalAuth・TCPRoute）。`kubernetes/apps/lab/` に置き、終わったら消す | 🆕 M7 |
| AI | k8s 用 MCP サーバー（読み取り専用）で Claude からクラスタを調べる。kagent を試す。Ollama は CPU で小さいモデルだけ（Vega 8 の GPU は当てにしない） | 🆕 M8 |

## 5. リソースの見積もり（目安）

メモリ約28GB・4コア8スレッドに収める。数字は各チャートの既定値からの概算で、M3 以降は実測で上書きする。

| まとまり | メモリの目安 |
|---|---|
| Talos・etcd・コントロールプレーン | 2〜3GB |
| Cilium・Hubble・（Tetragon） | 1〜1.5GB |
| Flux・cert-manager・metrics-server・local-path | 0.7GB |
| kube-prometheus-stack | 2.5〜3.5GB |
| Alloy・Loki・Tempo | 1.5〜2.5GB |
| Kyverno・Trivy Operator | 1〜1.5GB |
| Velero・CloudNativePG（DB 1つ） | 1GB |
| Tailscale・MCP サーバー・アプリ | 1〜2GB |
| **合計** | **約 11〜15GB**（Ollama を動かすときは ＋4〜8GB） |

ディスクは EPHEMERAL 200GiB（イメージ・ログ・etcd）と local-path 約730GiB で足りる見込み。Prometheus（18GB）とログ基盤（上限を決める）を最大の消費者として監視する。

## 6. ディレクトリ構成（最終形）

```
talos/                         Talos のスキーマ・パッチ・暗号化した秘密
kubernetes/
  clusters/homelab/            Flux の入口（flux-system と、段ごとの Kustomization）
  infrastructure/
    controllers/               CRD とコントローラー（Cilium, cert-manager, local-path, metrics-server, Kyverno, Velero, CNPG, Tailscale …）
    configs/                   それらの CR（LB プール, Gateway, ClusterIssuer, ポリシー, バックアップの予定 …）
  monitoring/                  kube-prometheus-stack, Alloy, ログ基盤, Tempo, ダッシュボード
  apps/                        アプリ（sample, lab/ …）
docs/                          design（M1 の仕様）/ architecture（この文書）/ roadmap / runbook / hardware
scripts/                       PC から使う PowerShell（node.ps1, gen-config.ps1, etcd のバックアップ …）
.claude/wiki/                  作業の記録と学び（問題・原因・対処）
renovate.json                  （M2 で追加）
```

段の詳しい決まりは [kubernetes/README.md](../kubernetes/README.md)。

## 7. 決定事項（理由つき）

M1 の決定は [design.md](design.md#決定事項理由つき)。ここでは最終形のために足したものだけ書く。

| 項目 | 決定 | 理由 |
|---|---|---|
| 版の更新 | Renovate（GitHub App） | Flux の HelmRelease を読める。公開リポジトリなら無料。PR で差分とリリースノートを読む学習になる |
| ログの収集 | Grafana Alloy | Promtail は EOL。Alloy はメトリクス・ログ・トレースを1つで扱える |
| トレース | OpenTelemetry ＋ OBI（eBPF）＋ Tempo | 計装のためにアプリを書き換えずに済む。今の標準の流れ |
| ポリシー | VAP/MAP ＋ Kyverno の併用 | 組み込みの仕組みと定番の外部ツールの両方を理解するため |
| 家の外から | Tailscale Operator | ポートを開けずに済み、公開リポジトリでも入口が見えない |
| DB | CloudNativePG | Kubernetes で DB を運用する定番。オペレーターの考え方を学べる |
| 外部の秘密管理 | 入れない | SOPS で足りる。部品を増やさない |
| サービスメッシュ | 入れない | シングルノードで効果が薄い。必要な機能（mTLS など）は Cilium で試せる |
| 分散ストレージ | 入れない | ノード1台・SSD 1枚では意味がない |

## 8. 未決事項

| 項目 | 候補 | 決める時期 |
|---|---|---|
| ~~通知先~~ | → **Discord**（Webhook。URL は SOPS で暗号化）に決定（2026-11-30） | — |
| ~~バックアップ先~~ | → **Windows PC 上の S3 互換サーバー**に決定（2026-11-30）。どのソフトにするか（Garage など）は M5-0 で比べて決める | — |
| ログ基盤 | Loki / VictoriaLogs（比べて片方を残す） | M3 の中 |
| ルーターの DNS に登録できるか | ルーターの機能を確かめる | M2 |
| PAT を失効させても Flux の同期が続くか | 確かめて、駄目なら自前の鍵か GitHub App に替える | M2 の最初（R0） |

## 9. 部品と版

導入済みのものは実際の版、これからのものは書いた時点の調べ。

| 部品 | 版 | 置き場所 |
|---|---|---|
| Talos | 1.14.6 | `talos/patches/disk.yaml`、[talos/README.md](../talos/README.md) |
| Kubernetes | 1.37.1（最新は 1.37.2、1.38 が近い） | Talos の既定 |
| Cilium | 1.20.5（テスト範囲は k8s 1.33〜1.36。1.37 は動作確認のみ） | `kubernetes/infrastructure/controllers/cilium/` |
| Gateway API の CRD | v1.6.3（standard） | `kubernetes/infrastructure/controllers/gateway-api/` |
| Flux | 2.10.1 | `kubernetes/clusters/homelab/flux-system/` |
| cert-manager | v1.21.3 | `kubernetes/infrastructure/controllers/cert-manager/` |
| local-path-provisioner | v0.0.37 | `kubernetes/infrastructure/controllers/local-path/` |
| metrics-server | chart 3.14.0（＋ kubelet-serving-cert-approver v0.12.1） | `kubernetes/infrastructure/controllers/metrics-server/` |
| kube-prometheus-stack | chart 93.9.0 | `kubernetes/monitoring/kube-prometheus-stack/` |
| PC のツール | talosctl 1.14.6 / kubectl 1.37.2 / helm 4.3.2 / flux 2.10.1 / sops 3.13.3 / age 1.3.2 | [talos/README.md](../talos/README.md) |

# 仕様: talos-homelab の最終構成（到達目標）

> [design.md](design.md) はマイルストーン1（基盤）の仕様。この文書は、そのあとのマイルストーン2〜8まで進めたときの**最終形**を決める。
> 進める順番と細かい手順は [roadmap.md](roadmap.md)、日々の操作は [runbook.md](runbook.md) に書く。
> **2026-12-01 に、M2〜M8 の実装結果に合わせて全面的に更新した**（導入済み・準備のみ・外したものを区別している）。版は実物（各 HelmRelease とマニフェスト）が正。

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

  subgraph E2["🖥️ E2 192.168.210.13"]
    direction TB
    gw["🚪 Gateway homelab<br/>192.168.210.240"]
    api["⚙️ Talos API・k8s API"]
    bk["📦 Velero・CloudNativePG"]
    flux["🔄 Flux"]
    alert["🔔 Alertmanager"]
    ts["🔐 Tailscale Operator<br/>（準備のみ）"]
    dns["📖 CoreDNS<br/>192.168.210.241"]
  end

  subgraph cloud["☁️ インターネット"]
    direction TB
    gh["🐙 GitHub<br/>talos-homelab（公開）"]
    renovate["🤖 Renovate"]
    discord["💬 Discord"]
    phone["📱 スマホなど（家の外）"]
  end

  browser -- "名前を引く" --> dns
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
  class gw,ts,dns entry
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
  L7["<b>アプリと AI</b> 🟢 導入済み<br/>sample（メモ帳）・Gatus（DB つき）・Ollama（CPU）・読み取り専用の MCP（PC 側から接続）"]
  L6["<b>データ</b> 🟢 導入済み<br/>CloudNativePG（PostgreSQL）・Velero（PVC）・PC 上の S3"]
  L5["<b>守り</b> 🟢 導入済み<br/>Pod Security・NetworkPolicy・VAP/MAP・Kyverno・Trivy Operator・Tetragon"]
  L4["<b>観測</b> 🟢 導入済み<br/>Prometheus・Alertmanager・Grafana ／ Alloy・Loki・Tempo・OBI"]
  L3["<b>入口と名前</b> 🟢 導入済み（Tailscale は準備のみ）<br/>Gateway API（Cilium）・cert-manager（自己署名 CA）・CoreDNS（LAN 向け）"]
  L2["<b>GitOps</b> 🟢 導入済み<br/>Flux（SOPS で復号）・Renovate（Actions）・通知（Discord へ切替可）"]
  L1["<b>ネットワークと保存</b> 🟢 導入済み<br/>Cilium（kube-proxy 置換・LB-IPAM＋L2・Hubble）・local-path（約730GiB）"]
  L0["<b>OS</b> 🟢 導入済み<br/>Talos 1.14 ／ Kubernetes 1.37（Image Factory）"]
  HW["<b>機材</b> 🟢<br/>BOSGAME E2 ／ Ryzen 5 3550H ／ メモリ 32GB ／ NVMe 1TB"]

  L7 --- L6 --- L5 --- L4 --- L3 --- L2 --- L1 --- L0 --- HW

  classDef ext fill:#f1f5f9,stroke:#64748b,stroke-width:1.5px,color:#1e293b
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

色は層の役割（全体図と同じ色分け）、🟢 は導入済み。項目ごとの状態は下の「各層の構成」の表。

### 3.3 Flux の段（Kustomization）の依存関係

`kubernetes/clusters/homelab/` の1ファイルが1つの段。CRD を入れる段（左）と、その CR を置く段（`-configs`）を分けてあるのは、作り直したときに CRD が無くて失敗するのを避けるため。`flux get ks` は依存の順に Ready になる。

```mermaid
flowchart LR
  gs["flux-system<br/>Flux 本体・GitRepository"]
  infra["infrastructure<br/>Cilium・Gateway API CRD・cert-manager<br/>local-path・metrics-server・PriorityClass"]
  infraC["infrastructure-configs<br/>LB プール・Gateway・ClusterIssuer"]
  mon["monitoring<br/>kube-prometheus-stack・Headlamp"]
  monC["monitoring-configs<br/>アラート・ダッシュボード"]
  obs["observability<br/>Loki・Alloy・Tempo・OBI"]
  obsC["observability-configs<br/>Grafana のデータソース"]
  sec["security<br/>Kyverno・Trivy Operator・Tetragon"]
  secC["security-configs<br/>VAP/MAP・Kyverno のポリシー・TracingPolicy"]
  data["data<br/>CloudNativePG・Velero"]
  dataC["data-configs<br/>Gatus の DB・バックアップの予定"]
  plat["platform<br/>CoreDNS（LAN 向け）・通知"]
  ai["ai<br/>Ollama・MCP 用の権限"]
  aiC["ai-configs"]
  apps["apps<br/>sample"]

  gs --> infra --> infraC
  infraC --> mon --> monC
  mon --> obs --> obsC
  infraC --> sec
  sec --> secC
  mon --> secC
  infraC --> data --> dataC
  infraC --> plat
  infraC --> ai --> aiC
  infraC --> apps
```

実験用の `kubernetes/apps/lab/` と、準備だけの `kubernetes/optional/tailscale/` は Flux の対象外（手で `kubectl apply -k`）。

### 3.4 名前空間と役割

| namespace | 役割 | Pod Security |
|---|---|---|
| `kube-system` | Cilium・CoreDNS（クラスタ内）・metrics-server・Talos の部品 | privileged |
| `flux-system` | Flux のコントローラー | ラベルなし（Talos の既定の baseline） |
| `cert-manager` / `gateway` | 証明書の発行 / 入口の Gateway `homelab` | ラベルなし（baseline） |
| `local-path-storage` | StorageClass `local-path` のプロビジョナー | privileged（hostPath を扱う） |
| `monitoring` | Prometheus・Alertmanager・Grafana・各種の設定 | privileged（node-exporter がホストを見る） |
| `headlamp` | クラスタの画面。既定拒否の NetworkPolicy あり | restricted |
| `observability` | Loki・Alloy・Tempo。OBI は eBPF のため専用の namespace を privileged にして分けてある | restricted（OBI の namespace は privileged） |
| `kyverno` / `trivy-system` / `tetragon` | ポリシー / 脆弱性の走査 / 実行時の監視 | restricted / restricted / privileged（eBPF） |
| `dns` / `notifications` | LAN 向け CoreDNS / Flux・Alertmanager の通知の受け口 | restricted |
| `cnpg-system` / `velero` / `gatus` | DB のオペレーター / PVC のバックアップ / Gatus と `gatus-db` | restricted（`velero` は node-agent が hostPath を読むため privileged） |
| `ai` | Ollama、MCP 用の読み取り専用 ServiceAccount | restricted |
| `sample` | メモ帳。既定拒否の NetworkPolicy あり | restricted |

Pod Security の値は各 `namespace.yaml` のラベルが正で、特権が要るものには理由のコメントを書いてある。

## 4. 各層の構成

凡例: ✅ 導入済み ／ 🟡 準備のみ・一部 ／ 🔜 未実施

### 4.1 ハードウェアと OS

| 項目 | 構成 | 状態 |
|---|---|---|
| ノード | BOSGAME E2（Ryzen 5 3550H 4C/8T、32GB（OS から約28GB）、NVMe 1TB 1枚）。詳細は [hardware.md](hardware.md) | ✅ |
| OS | Talos Linux。Image Factory のスキーマ（`talos/schematic.yaml`）で拡張とカーネル引数を固定 | ✅ |
| 設定 | `talosctl gen config` ＋ `talos/patches/`（`common`・`network`・`disk`・`logging`・`user-namespaces`）。`scripts/gen-config.ps1` で生成 | ✅ |
| ログの送り先 | `logging.yaml` で Talos のログを固定 ClusterIP `10.96.0.100`（Alloy）へ。kernel は `KmsgLogConfig` | ✅ |
| 電源 | Wake-on-LAN（`scripts/node.ps1`） | ✅ |
| 版の追従 | Renovate がインストーラーの版と talosctl の版を PR にする（正規表現の manager） | ✅（確認待ち） |

### 4.2 ネットワークと名前解決

| 項目 | 構成 | 状態 |
|---|---|---|
| ノードの IP | `192.168.210.13/24`（固定）、GW・DNS `192.168.210.254`、ホスト名 `talos-e2` | ✅ |
| CNI | Cilium 1.20.5（kube-proxy なし、KubePrism `localhost:7445` 経由） | ✅ |
| LoadBalancer | Cilium LB-IPAM ＋ L2 アナウンス（`eno1`）。範囲 `192.168.210.240〜249` | ✅ |
| 入口 | Gateway API。Gateway `homelab` が `.240` で `*.home.arpa` を受け、HTTP は HTTPS へ転送 | ✅ |
| DNS | クラスタ内の CoreDNS（v1.14.7）が `192.168.210.241` で `*.home.arpa → .240` を返し、ほかは上流へ転送。ルーターは触れないため。PC やスマホの DNS を向ける（[runbook 10.1](runbook.md#101-lan-向け-dns)）。向けない間は hosts | ✅ |
| 通信の制限 | `headlamp`・`sample` は手書きの CiliumNetworkPolicy、ほかはラベル `homelab.dev/default-deny=true` で Kyverno が既定拒否を自動生成。Hubble で落ちた通信を見る | ✅ |
| 家の外から | Tailscale Kubernetes Operator（準備のみ。[tailscale.md](tailscale.md)）。ルーターのポートは開けない | 🟡 |
| LB の IP の使い道 | `.240` Gateway、`.241` LAN 向け DNS、`.242〜.249` は空き | — |

### 4.3 GitOps・通知・版管理

| 項目 | 構成 | 状態 |
|---|---|---|
| GitOps | Flux 2.10.1。`kubernetes/clusters/homelab/` が入口（3.3 の図） | ✅ |
| 外部マニフェスト | Flux が GitHub から取りに行くと取得で固まった。`scripts/vendor-remote.sh` で `vendor/` に取り込む（Gateway API の CRD・local-path） | ✅ |
| チャートの取得 | cert-manager と kube-prometheus-stack は公式の OCI（`OCIRepository` の `ref.tag` ＋ `chartRef`、2026-12-01 に移行）。それ以外は HelmRepository（Cilium は CNI の根幹なので急がない。metrics-server・headlamp は OCI 配布が無い） | ✅ |
| 通知 | Flux の Provider/Alert（v1）と Alertmanager の receiver。送り先は今はクラスタ内の受け口で、Discord への切り替えは `scripts/set-discord-webhook.ps1`（[runbook 10.2](runbook.md#102-通知を-discord-に切り替える)） | ✅（切替はユーザーの操作） |
| 版の更新 | Renovate を GitHub Actions で自前実行（毎週）。公開から7日未満の版は待つ（`minimumReleaseAge`）。Actions の `GITHUB_TOKEN` の PR では他の workflow が自動で走らない | ✅ |
| 鍵 | Flux は読み取り専用の Deploy Key（自前の SSH 鍵。PAT を使わない） | ✅ |

### 4.4 秘密情報と証明書

| 項目 | 構成 | 状態 |
|---|---|---|
| 秘密 | SOPS（age）。`talos/*.sops.yaml` は全体、`kubernetes/**/*.sops.yaml` は `data`/`stringData` だけ暗号化 | ✅ |
| 鍵の置き場 | age の秘密鍵は PC（`%APPDATA%\sops\age\keys.txt`）とパスワードマネージャー。クラスタには `flux-system/sops-age` | ✅ |
| 外部の秘密管理 | 入れない（External Secrets Operator は保守体制が一時止まった経緯があり、SOPS で足りるため） | — |
| 証明書 | cert-manager の自己署名ルート CA（10年）→ ClusterIssuer `homelab-ca` → `*.home.arpa` のワイルドカード証明書。期限は Prometheus のアラートで見る | ✅ |
| 漏えい防止 | gitleaks（コミット前・push 前のフック）、Actions の全履歴検査、GitHub の secret scanning と push protection | ✅ |

### 4.5 ストレージとバックアップ

```mermaid
flowchart LR
  subgraph E2["E2"]
    pg["gatus-db<br/>CloudNativePG"]
    pvc["PVC（local-path）<br/>sample など"]
    etcd["etcd"]
    velero["Velero（Kopia）"]
    barman["Barman Cloud プラグイン<br/>＋ WAL"]
  end
  subgraph PC["Windows PC"]
    relay["python の TCP 中継<br/>0.0.0.0:39000"]
    rclone["rclone serve s3<br/>127.0.0.1:39001"]
    snap["etcd スナップショット<br/>毎日 21:00・14日分"]
  end
  pg --> barman -- "毎日 20:00・WAL は常時" --> relay
  pvc --> velero -- "毎日 20:30・保持7日" --> relay
  relay --> rclone
  etcd -. "talosctl etcd snapshot" .-> snap
```

| 項目 | 構成 | 状態 |
|---|---|---|
| SSD の割り方 | EPHEMERAL（`/var`）上限 200GiB、残り約730GiB をユーザーボリューム `local-path`（XFS） | ✅ |
| StorageClass | local-path-provisioner（既定）。`defaultVolumeType: local` にして、Velero が PV を飛ばさないようにしてある | ✅ |
| etcd | `talosctl etcd snapshot` を PC に保存。Windows のタスクスケジューラで毎日 21:00、14日より古いものを消す | ✅ |
| バックアップ先 | **この Windows PC 上の S3**（`rclone serve s3` v1.76.0 ＋ python の TCP 中継）。Garage は Windows 版の公式バイナリが無く、MinIO のコミュニティ版は 2025-10 から更新が止まっているため。新しい exe の待ち受けは管理者なしでは Windows のファイアウォールを通せないので、既存の許可がある python の中継を通す | ✅ |
| DB | CloudNativePG 1.30.2 ＋ Barman Cloud プラグイン v0.16.0。毎日 20:00 と WAL の常時アーカイブ。時点指定の復元（PITR）の訓練に成功 | ✅ |
| PVC | Velero 1.18.2（Kopia のファイル単位）。`sample-daily` が毎日 20:30、保持7日。namespace を消して戻し、データの sha が一致 | ✅ |
| 監視 | Gatus が「バックアップ先の S3（PC）」を監視 | ✅ |
| 制約 | PC が寝ていると取れない。WAL は DB 側に溜まる。S3 のデータも同じ家の中にあるので、災害には耐えない | — |
| 方針 | 「同じ SSD にバックアップを置かない」「戻せることを訓練で確かめるまでバックアップとは呼ばない」。データ込みの作り直し訓練（M5-3）で、Velero と CNPG から戻せることを確かめた（2026-12-01、約20分半） | — |

### 4.6 観測（メトリクス・ログ・トレース）

```mermaid
flowchart LR
  subgraph src["発生源"]
    pods["Pod のログ"]
    talos["Talos のログ<br/>（machined・kernel）"]
    app["gatus など<br/>（HTTP・SQL）"]
    metrics["各コンポーネントの /metrics"]
  end
  alloy["Alloy"]
  obi["OBI（eBPF）"]
  loki[("Loki<br/>20Gi・7日")]
  tempo[("Tempo")]
  prom[("Prometheus<br/>10日・18GB")]
  graf["Grafana<br/>https://grafana.home.arpa"]
  am["Alertmanager"]

  pods -- "Kubernetes API 経由" --> alloy
  talos -- "10.96.0.100:5170/5171" --> alloy
  alloy --> loki
  app -. "コードを変えずに計装" .- obi
  obi -- "OTLP" --> tempo
  metrics -- "ServiceMonitor/PodMonitor" --> prom
  prom --> am
  loki --> graf
  tempo --> graf
  prom --> graf
  graf -. "derivedFields でログ→トレース" .- tempo
```

| 項目 | 構成 | 状態 |
|---|---|---|
| メトリクス | kube-prometheus-stack 93.9.0（Prometheus 保存 10日・18GB、Alertmanager、Grafana）。Cilium・Hubble・Flux・cert-manager・Trivy のメトリクスとダッシュボードを Git で配る | ✅ |
| ログ | Grafana Alloy 1.16.0（チャート。Promtail は 2026-03 に EOL）が Pod（Kubernetes API 経由なので restricted のまま）と Talos のログを集め、Loki 3.7.10（チャート 21.2.3、単一バイナリ、20Gi・7日）へ。ラベルは namespace・pod・container・app の4つだけ | ✅ |
| 比較 | VictoriaLogs と実測で比べ、Grafana にそのまま繋がり derivedFields が標準な Loki を採用（VictoriaLogs は削除。[Wiki](../.claude/wiki/patterns/loki-vs-victorialogs.md)） | ✅ |
| トレース | OBI v1.0.0（eBPF、チャート 0.16.4）→ Tempo（チャート 3.2.1）。対象は Gatus（`GET /health`、`SELECT`/`INSERT`）。busybox の httpd は fork 型でスパンが出ない | ✅ |
| ネットワーク観測 | Hubble（`hubble observe` と Grafana のダッシュボード） | ✅ |
| アラート | Alertmanager → 通知。ディスク（/var・local-path）、証明書の期限、Flux の失敗など。平常時に鳴るのは Watchdog だけ | ✅ |
| 画面 | Grafana と Headlamp ＋ Flux プラグイン（`https://headlamp.home.arpa`）。ダッシュボードは ConfigMap でラベル `grafana_dashboard: "1"`。values の ConfigMap には `reconcile.fluxcd.io/watch: Enabled` | ✅ |
| 状態の要約 | `scripts/cluster-status.ps1`（Talos・ノード・Flux・Pod・アラート・証明書・etcd バックアップを1回で） | ✅ |

### 4.7 セキュリティとポリシー（層）

```mermaid
flowchart TB
  a["Git の入口<br/>gitleaks・pre-commit/pre-push・Actions・push protection<br/>公開前に秘密を止める"]
  b["API の入口（作るとき）<br/>Pod Security（namespace の enforce）・VAP/MAP<br/>latest タグ禁止・requests 必須・既定ラベル"]
  c["Kyverno（作ったあと）<br/>namespace に既定拒否を自動生成・署名の検証（Audit）"]
  d["通信<br/>CiliumNetworkPolicy（既定拒否＋必要な許可）・Hubble で DROPPED を見る"]
  e["実行前後の検査<br/>Trivy Operator（イメージの脆弱性・設定）"]
  f["実行時<br/>Tetragon（プロセスの起動を記録）"]
  a --> b --> c --> d --> e --> f
```

| 層 | 構成 | 状態 |
|---|---|---|
| Pod Security | 全 namespace に `enforce` を明示。アプリは `restricted`、例外は理由をコメントに | ✅ |
| 組み込みのポリシー | ValidatingAdmissionPolicy `homelab-no-latest-tag`・`homelab-require-requests`、MutatingAdmissionPolicy `homelab-default-labels`。ラベル `homelab.dev/policy=enforced` の namespace だけ。Warn+Audit で試してから Deny+Audit | ✅ |
| Kyverno | チャート 3.10.0（1.20.0）。1.20 は旧 `ClusterPolicy` の作成を拒否するので `GeneratingPolicy`・`ImageValidatingPolicy`（`policies.kyverno.io/v1`）。`homelab.dev/default-deny=true` で `default-deny-dns-only` を自動生成 | ✅ |
| 使い分け | 1つのリクエストの中身だけで決まるものは VAP/MAP（API サーバー内で動き、止まらない）。生成・外部（署名）・レポートは Kyverno（[Wiki](../.claude/wiki/patterns/vap-vs-kyverno.md)） | ✅ |
| 脆弱性 | Trivy Operator 0.38.1（Standalone）。Critical は1件残る（Gatus の DB の `postgresql:18.7` の libxml2。修正版なし）。kagent の1件は、kagent を外して解消 | ✅ |
| 実行時 | Tetragon 1.8.0。コンテナ内のシェルの起動を記録。`kubectl exec` は kprobe に出ず `process_exec` で見える。メモリ上限 384Mi | ✅ |
| RBAC | 人は admin（talosctl が出す kubeconfig）。Headlamp は閲覧用と運用用のトークンを期限付きで発行。AI 用の MCP は読み取り専用の ServiceAccount（Secret・exec・トークン発行なし） | ✅ |

### 4.8 アプリケーションと AI

| 項目 | 構成 | 状態 |
|---|---|---|
| サンプルアプリ | PVC・HTTPRoute・TLS を通しで使うメモ帳（busybox の httpd と CGI、`kubernetes/apps/sample/`、`https://sample.home.arpa`） | ✅ |
| Gatus | HTTP の監視。DB は CloudNativePG の `gatus-db`（バックアップと PITR の題材）。OBI の対象 | ✅ |
| 新機能の実験 | `kubernetes/apps/lab/`（in-place のリソース変更、user namespaces、HPA の 0 台、ListenerSet・TCPRoute、Flux の OCI、DRA）。結果は [README](../README.md#kubernetes-137-の新機能の実験m7)。実験物はクラスタから消した | ✅ |
| MCP | `containers/kubernetes-mcp-server` 0.1.3 を PC 側の Claude Code から stdio で使う（`.mcp.json`）。`read_only`・Secret 禁止。kubeconfig は期限 7日のトークン（`scripts/mcp-kubeconfig.ps1`）。ほかの候補は書き込みを止められない／ツールサーバー自体が apply・exec を持つため見送り | ✅ |
| Ollama | 0.40.18（CPU）。qwen3:4b と llama3.2:3b。メモリ上限 6Gi。認証が無いので Route は出さず port-forward | ✅ |
| kagent | 0.10.7 を試し、4B モデルでは1質問に 267〜503 秒かかり答えも浅いので**外した**（[Wiki](../.claude/wiki/patterns/kagent-small-model.md)） | 外した |
| Tailscale | 準備のみ | 🟡 |

### 4.9 PriorityClass と資源の方針

シングルノードで、メモリを食いつぶす部品が基盤を巻き込まないようにする。

| 方針 | 内容 |
|---|---|
| PriorityClass | `homelab-infra`（1000000）: 基盤・監視・観測・セキュリティ・データのコントローラー。`homelab-apps`（1000、`preemptionPolicy: Never`）: アプリ・Ollama・Trivy の scan Job（一時的に重く、基盤を追い出さないため） |
| requests / limits | 全コンポーネントに付ける。**メモリの limits は実測の最大のおよそ2倍**。CPU は requests だけ（limits を付けて絞らない） |
| 実測で直した例 | Velero 192Mi → 384Mi（OOMKilled）、Tetragon 256Mi → 384Mi（ポリシー読み込みで OOMKilled）、Ollama は実測の最大 4.1GiB に対し 6GiB |
| 合計の目安 | 観測の limits 合計 約1.9GiB、セキュリティ 約2.1GiB（5 章） |
| 保存 | local-path で、Prometheus 18GB・Loki 20Gi（7日）・Ollama 30Gi など、容量と保持期間に上限 |

## 5. リソースの見積もり（目安）

メモリ約28GB・4コア8スレッドに収める。M3 以降は実測で上書きした。

| まとまり | メモリ |
|---|---|
| Talos・etcd・コントロールプレーン | 2〜3GB |
| Cilium・Hubble | 1〜1.5GB |
| Flux・cert-manager・metrics-server・local-path | 0.7GB |
| kube-prometheus-stack | 2.5〜3.5GB |
| 観測（Alloy・Loki・Tempo・OBI）の limits 合計 | 約1.9GiB |
| セキュリティ（Kyverno・Trivy Operator・Tetragon）の limits 合計 | 約2.1GiB |
| Velero・CloudNativePG・Gatus | 1GB 前後 |
| Ollama（モデルを載せたとき） | 3〜4GiB（上限 6GiB） |

ディスクは EPHEMERAL 200GiB（イメージ・ログ・etcd）と local-path 約730GiB で足りている。Prometheus（18GB）と Loki（20Gi）が最大の消費者。

## 6. ディレクトリ構成

```
talos/                         Talos のスキーマ・パッチ・暗号化した秘密
kubernetes/
  clusters/homelab/            Flux の入口（flux-system と、段ごとの Kustomization）
  infrastructure/              controllers（Cilium・Gateway API・cert-manager・local-path・metrics-server・PriorityClass）と configs
  monitoring/                  kube-prometheus-stack・Headlamp・アラート・ダッシュボード
  observability/               Loki・Alloy・Tempo・OBI・Grafana のデータソース
  security/                    Kyverno・Trivy Operator・Tetragon と、VAP/MAP・Kyverno のポリシー
  data/                        CloudNativePG・Velero・Gatus の DB とバックアップの予定
  platform/                    LAN 向け CoreDNS・通知
  ai/                          Ollama・MCP 用の読み取り専用の権限
  apps/                        sample、lab/（実験。Flux の対象外）
  optional/                    tailscale（準備のみ。Flux の対象外）
docs/                          design（M1 の仕様）/ architecture（この文書）/ roadmap / runbook / hardware / tailscale
scripts/                       PC から使うスクリプト（node・gen-config・etcd のバックアップ・S3 サーバー・MCP の kubeconfig・検査 など）
.claude/wiki/                  作業の記録と学び（問題・原因・対処）
renovate.json                  Renovate の設定
```

段の詳しい決まりは [kubernetes/README.md](../kubernetes/README.md)。

## 7. 決定事項（理由つき）

M1 の決定は [design.md](design.md#決定事項理由つき)。ここでは最終形のために足したものだけ書く。

| 項目 | 決定 | 理由 |
|---|---|---|
| 版の更新 | Renovate を GitHub Actions で自前実行 | App を入れずに済み、設定が Git に残る。PR で差分とリリースノートを読む学習になる |
| ログ基盤 | Loki（VictoriaLogs は実測して削除） | VictoriaLogs の方が速く小さいが差は数十〜200ms。Grafana にプラグイン無しで繋がり、ログ→トレースが標準で書ける |
| ログの収集 | Grafana Alloy | Promtail は EOL。Pod のログは API 経由で restricted のまま集められる |
| トレース | OBI（eBPF）＋ Tempo | アプリを書き換えずに済む。fork 型の httpd には効かないので、常駐の Gatus を対象にした |
| ポリシー | VAP/MAP ＋ Kyverno の併用 | 単純な決まりは API サーバー内の CEL（止まらない）、生成と署名は Kyverno。Kyverno 1.20 は新形式のポリシーだけ |
| バックアップ先 | PC 上の `rclone serve s3` ＋ python の中継 | Garage は Windows の公式バイナリなし、MinIO のコミュニティ版は更新停止。管理者なしで Windows のファイアウォールを通すため |
| DB | CloudNativePG ＋ Barman Cloud | オペレーターの考え方と PITR を学べる |
| DNS | クラスタ内の CoreDNS | ルーターの設定に触れないため。LB の IP `.241` で LAN に出す |
| MCP サーバー | containers/kubernetes-mcp-server | TOML で read_only と Secret 禁止にできる。npm の provenance があり postinstall なし |
| kagent | 試して外した | 4B モデルの CPU 推論では1質問に数分かかり実用にならない |
| 家の外から | Tailscale Operator（準備のみ） | ポートを開けずに済む。OAuth クライアントの作成待ち |
| 外部の秘密管理 / サービスメッシュ / 分散ストレージ | 入れない | SOPS で足りる／シングルノードで効果が薄い／ノード1台・SSD 1枚では意味がない |

## 8. 未決事項

| 項目 | 内容 | 時期 |
|---|---|---|
| Renovate の Dependency Dashboard | 済（M2-1。PR のマージ→反映まで確かめた） | — |
| Discord への切り替え | Webhook を作り `scripts/set-discord-webhook.ps1` | ユーザーの操作 |
| Tailscale（M6） | OAuth クライアントの作成と、実機への導入 | ユーザーの操作 |
| データ込みの作り直し訓練（M5-3） | 済（2026-12-01、約20分半） | — |
| Flux Operator・ExternalAuth | Flux Operator は ResourceSet だけ試して済。ExternalAuth は experimental チャネルが要るため見送り | — |
| Trivy の Critical 1件 | libxml2 の修正版待ち | 継続 |

## 9. 部品と版

導入済みのものは実物（各 HelmRelease の `version` とマニフェスト）の版。

| 部品 | 版 | 置き場所 |
|---|---|---|
| Talos | 1.14.6 | `talos/patches/disk.yaml`、[talos/README.md](../talos/README.md) |
| Kubernetes | 1.37.1 | Talos の既定 |
| Cilium | 1.20.5 | `kubernetes/infrastructure/controllers/cilium/` |
| Gateway API の CRD | v1.6.3（standard、`vendor/`） | `kubernetes/infrastructure/controllers/gateway-api/` |
| Flux | 2.10.1 | `kubernetes/clusters/homelab/flux-system/` |
| cert-manager | v1.21.3 | `kubernetes/infrastructure/controllers/cert-manager/` |
| local-path-provisioner | v0.0.37 | `kubernetes/infrastructure/controllers/local-path/` |
| metrics-server | chart 3.14.0 | `kubernetes/infrastructure/controllers/metrics-server/` |
| kube-prometheus-stack | chart 93.9.0 | `kubernetes/monitoring/kube-prometheus-stack/` |
| Headlamp | chart 0.46.0 | `kubernetes/monitoring/headlamp/` |
| Loki / Alloy / Tempo / OBI | chart 21.2.3（Loki 3.7.10）/ 1.16.0 / 3.2.1 / 0.16.4（OBI v1.0.0） | `kubernetes/observability/controllers/` |
| Kyverno / Trivy Operator / Tetragon | chart 3.10.0（Kyverno 1.20.0）/ 0.38.1 / 1.8.0 | `kubernetes/security/controllers/` |
| CloudNativePG / Velero | chart 0.29.2（CNPG 1.30.2、Barman Cloud v0.16.0）/ chart 12.2.5（Velero 1.18.2） | `kubernetes/data/controllers/` |
| CoreDNS（LAN 向け） | v1.14.7 | `kubernetes/platform/dns/` |
| Ollama | 0.40.18 | `kubernetes/ai/controllers/ollama/` |
| kubernetes-mcp-server | 0.1.3 | `.mcp.json` |
| rclone | v1.76.0 | [runbook 9.1](runbook.md#91-バックアップ先の-s3この-windows-pc) |
| Tailscale Operator | chart 1.104.7（準備のみ） | `kubernetes/optional/tailscale/` |
| PC のツール | talosctl 1.14.6 / kubectl 1.37.2 / helm 4.3.2 / flux 2.10.1 / sops 3.13.3 / age 1.3.2 | [talos/README.md](../talos/README.md) |

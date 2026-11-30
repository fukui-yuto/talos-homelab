# 仕様: talos-homelab マイルストーン1（シングルノード k8s の基盤）

> この文書だけ読めば実装を始められるように書いています。Talos・Cilium・Flux などの設定項目は版で変わるため、**実装時に必ず公式ドキュメント（context7）で確認**し、ここに書いた項目名は「何をしたいか」の目安として扱ってください。
>
> マイルストーン2以降の最終構成は [architecture.md](architecture.md)、作業の予定は [roadmap.md](roadmap.md)、運用の手順は [runbook.md](runbook.md)。

## 目的・成功の基準

- 目的: **学習・検証**。Talos / Kubernetes / GitOps の仕組みを理解し、「壊して作り直せる」状態を作る。稼働率は問わない。
- 成功の基準（すべて満たしたら完了）:
  1. BOSGAME E2 に Talos がインストールされ、固定 IP で `talosctl health` が通る。
  2. Cilium（kube-proxy なし）で Pod 間通信と LoadBalancer IP の払い出しが動く。
  3. Flux がこのリポジトリ（`main`）を見て、`kubernetes/` 以下を自動で反映する。
  4. Gateway API 経由で、自己署名 CA の HTTPS で Grafana とサンプルアプリが Windows PC のブラウザから開ける。
  5. サンプルアプリの PVC にデータを書き、Pod を消しても残っている。
  6. etcd のスナップショットを Windows PC に取得でき、手順書どおりに復元を試せる。
  7. リポジトリに平文の秘密情報が一つもない（gitleaks で漏れなし）。

## 範囲

### やること
- Talos のインストール（Image Factory のイメージ、USB から起動）
- machine config の生成（`talosctl gen config` ＋ `talos/patches/` のパッチ）
- Cilium（kube-proxy 置き換え、LB-IPAM ＋ L2 アナウンス、Gateway API、Hubble）
- Flux（GitHub のこのリポジトリから反映、SOPS 復号）
- local-path-provisioner（Talos のユーザーボリューム上）
- cert-manager（自己署名 CA の ClusterIssuer）
- metrics-server、kube-prometheus-stack（Prometheus ＋ Grafana）
- サンプルアプリ 1 つ（PVC・HTTPRoute・証明書を通しで使うもの）
- etcd スナップショットの取得と復元の手順

### やらないこと（マイルストーン1の範囲外）
- 家の外からのアクセス（Tailscale・Cloudflare Tunnel など）
- 複数ノード化、HA
- 分散ストレージ（Longhorn・Rook-Ceph）
- 常用サービスの運用、バックアップの自動化（Velero など）
- Renovate による版の自動更新（マイルストーン2の候補）

## 前提の環境

| 項目 | 内容 |
|---|---|
| ノード | BOSGAME E2 / Ryzen 5 3550H / 32GB / **SSD 1枚** |
| 構成 | シングルノード（コントロールプレーンにも Pod を載せる） |
| ノードの IP | **Talos の machine config で固定 IP**（値はリポジトリにそのまま書く） |
| 操作 PC | **Windows で直接**（PowerShell）。talosctl・kubectl・helm・flux・sops・age を入れる |
| 公開範囲 | 家の LAN 内のみ |
| リポジトリ | https://github.com/fukui-yuto/talos-homelab （public） |

## 構成と流れ

```mermaid
%%{init: {"theme": "base", "themeVariables": {"fontSize": "15px", "primaryTextColor": "#1e293b", "textColor": "#1e293b", "lineColor": "#64748b", "edgeLabelBackground": "#ffffff", "clusterBkg": "#f8fafc", "clusterBorder": "#cbd5e1", "titleColor": "#334155"}, "flowchart": {"curve": "basis", "padding": 14, "nodeSpacing": 28, "rankSpacing": 70, "htmlLabels": true, "wrappingWidth": 420}}}%%
flowchart LR
  pc["💻 Windows PC"]
  browser["🌐 ブラウザ"]

  subgraph E2["🖥️ E2（Talos、固定 IP）"]
    direction TB
    subgraph front["入口"]
      direction TB
      gw["🚪 Gateway の LB IP"]
      api["⚙️ Talos API・k8s API"]
    end
    subgraph work["載せるもの"]
      direction TB
      app["📝 sample app<br/>PVC＋HTTPRoute＋TLS"]
      mon["📈 metrics-server<br/>kube-prometheus-stack"]
    end
    subgraph platform["基盤"]
      direction TB
      cilium["🕸️ Cilium<br/>kube-proxy なし・LB-IPAM＋L2・Gateway API"]
      cm["🔏 cert-manager<br/>自己署名 CA"]
      lp["💽 local-path-provisioner<br/>/var/mnt/local-path"]
      flux["🔄 Flux<br/>kubernetes/ を反映（SOPS で復号）"]
    end
  end

  gh["🐙 GitHub（このリポジトリ）"]

  browser -- "https://*.home.arpa" --> gw
  pc -- "talosctl・kubectl" --> api
  gw --> app
  gw --> mon
  flux -- "pull" --> gh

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
  class pc,browser pc
  class gw entry
  class api,cilium,lp base
  class cm entry
  class app app
  class mon obs
  class flux gitops
  class gh ext
  style E2 fill:#f8fafc,stroke:#94a3b8,stroke-width:2px,color:#0f172a
  style front fill:#ffffff,stroke:#cbd5e1,color:#334155
  style work fill:#ffffff,stroke:#cbd5e1,color:#334155
  style platform fill:#ffffff,stroke:#cbd5e1,color:#334155
```

### 立ち上げの順番（鶏と卵の問題）
Flux 自体が動くには CNI が要る。そのため:
1. Talos を立ち上げる（CNI は `none`、kube-proxy は無効）。この時点ではノードは NotReady。
2. Gateway API の CRD を入れ、Cilium を **helm で手動インストール**する。
3. Flux を bootstrap する。
4. Flux の HelmRelease で、同じリリース名・同じ values の Cilium を引き継ぐ（以降は Git が正）。

## データ・インターフェース（ファイル構成）

```
talos/
  patches/
    common.yaml          # クラスタ名、CNI none、kube-proxy 無効、CP へのスケジュール許可、KubePrism
    network.yaml         # 固定 IP・ゲートウェイ・DNS・ホスト名
    disk.yaml            # インストール先ディスク、EPHEMERAL の上限、UserVolumeConfig(local-path)
  schematic.yaml         # Image Factory のスキーマ（拡張: siderolabs/amd-ucode）
  secrets.sops.yaml      # talosctl gen secrets の出力を SOPS で暗号化したもの
  README.md              # 生成・適用・アップグレードのコマンド
kubernetes/
  flux-system/           # flux bootstrap が作るもの
  infrastructure/
    cilium/              # HelmRelease + values、CiliumLoadBalancerIPPool、L2 アナウンスのポリシー、Gateway
    cert-manager/        # HelmRelease、自己署名 CA の ClusterIssuer
    local-path/          # local-path-provisioner（パスは /var/mnt/local-path）
    metrics-server/
  monitoring/
    kube-prometheus-stack/  # HelmRelease、Grafana の HTTPRoute
  apps/
    sample/              # Deployment + PVC + Service + HTTPRoute
  clusters/homelab/      # Flux の Kustomization（infrastructure → monitoring → apps の依存順）
docs/
  design.md              # この文書
  hardware.md            # 機材メモ（ディスク名・NIC・BIOS を実機で確認して記入）
  runbook.md             # 初回構築・作り直し・etcd バックアップ/復元の手順
.sops.yaml               # 暗号化ルール（age の公開鍵、暗号化するキー）
```

### 秘密情報
- **age の鍵 1 本**で SOPS 暗号化する。秘密鍵はリポジトリ外（Windows のユーザーフォルダ＋パスワードマネージャーにも控え）。公開鍵は `.sops.yaml` に書く。
- Talos の `secrets.yaml` は暗号化して `talos/secrets.sops.yaml` として置く。`controlplane.yaml`・`talosconfig`・`kubeconfig` は毎回生成するもので、リポジトリに置かない（`.gitignore` 済み）。
- Flux には age の秘密鍵を `flux-system` 名前空間の Secret（`sops-age`）として渡し、Kustomization の `decryption` で使う。
- Flux の GitHub への接続は **Deploy Key（読み取り専用）**にする。bootstrap 時だけ PAT を使い、使い終わったら PAT を失効させる。

### ネットワークの値（実装時に決めて記入）
| 項目 | 値 |
|---|---|
| ノードの IP / ゲートウェイ / DNS | `192.168.210.13/24` / `192.168.210.254` / `192.168.210.254`（リンク `eno1`） |
| LoadBalancer の IP 範囲（DHCP の範囲外） | （未記入。例: ノードと同じセグメントの 10 個程度） |
| Gateway の IP | LB 範囲から 1 つ固定 |
| ドメイン | `*.home.arpa`（例: `grafana.home.arpa`、`sample.home.arpa`） |
| 名前解決 | まず Windows の hosts ファイル。ルーターの DNS が使えれば後で移す |

### ストレージ（SSD 1枚）
- Talos はインストール先ディスクに EPHEMERAL（`/var`）を作り、既定では残り全部を使う。
- `VolumeConfig` で EPHEMERAL に上限を付け、空いた分に `UserVolumeConfig`（名前 `local-path`）を作る。Talos は `/var/mnt/local-path` にマウントする。
- local-path-provisioner の保存先をそこに向ける。名前空間には Pod Security の `privileged` ラベルを付ける（hostPath を使うため）。
- 容量の割り方は SSD の容量を確認してから決める（未決事項）。

## エッジケースとエラー時の動き

- **NIC が認識されない**: Talos の起動画面（ダッシュボード）で確認する。Realtek 系はたいてい標準のドライバで動くが、駄目なら Image Factory で拡張を足す。
- **ディスク名の取り違え**: `talosctl get disks --insecure` で実機の名前と型番を確かめ、`docs/hardware.md` に書いてからパッチに入れる。インストール先を間違えると消える。
- **Cilium を入れるまでノードは NotReady**: 正常。慌てて再インストールしない。
- **Pod Security に弾かれる**: Talos は既定で `baseline` を強制する。node-exporter・local-path など特権が要るものは名前空間に `pod-security.kubernetes.io/enforce: privileged` を付ける。
- **L2 アナウンスで IP に届かない**: LB の IP 範囲が DHCP 範囲と重なっていないか、L2 アナウンスのポリシーがノードの NIC 名に合っているかを確認する。
- **自己署名証明書の警告**: CA 証明書を Windows の「信頼されたルート証明機関」に入れる手順を runbook に書く。
- **age 鍵をなくした**: 暗号化した秘密は復号できない。Talos の秘密も作り直し（＝クラスタ再作成）になる。鍵の控えを必ず取る。
- **秘密を誤ってコミットした**: push 前なら履歴から消す。push 後は**鍵を作り直す**（履歴の書き換えだけでは不十分）。

## 決定事項（理由つき）

| 項目 | 決定 | 理由 |
|---|---|---|
| 目的 | 学習・検証 | ユーザーの回答。作り直せることを重視 |
| CNI / LB | Cilium（kube-proxy なし）、LB-IPAM ＋ L2 | MetalLB なしで LB まで賄え、学びが多い |
| GitOps | Flux | 軽い、SOPS の復号が標準で使え、公開リポジトリと相性が良い |
| ストレージ | local-path-provisioner | シングルノード・SSD 1枚では十分で単純 |
| 入口 / 証明書 | Cilium Gateway API ＋ cert-manager（自己署名 CA） | Ingress コントローラーを足さずに済む。家の中だけなので公的な証明書は不要 |
| IP | Talos で固定。公開リポジトリにそのまま書く | プライベート IP は外から届かないため実害がほぼない |
| config 生成 | talosctl ＋ パッチ | 公式の素のやり方で仕組みを理解するため |
| 操作 PC | Windows（PowerShell） | 今の PC をそのまま使う。手順も PowerShell で書く |
| Talos の秘密 | SOPS で暗号化してリポジトリに置く | PC が壊れても同じ鍵でクラスタを作り直せる |
| etcd のバックアップ先 | Windows PC | SSD 1枚なので、同じディスクに置くとディスクの故障で一緒に失われる |
| ドメイン | `*.home.arpa` | 家庭内ネットワーク用に予約された名前で、外の名前と衝突しない |
| Talos / k8s の版 | 実装時点の最新安定版に固定し、版を `talos/README.md` に記録 | 版で設定項目が変わるため |
| インストール方法 | 入れ替え前の Proxmox から kexec で Talos のメンテナンスモードを起動し、ネットワーク越しに apply-config | USB・BIOS 操作なしでこの PC から完結する（USB は予備） |
| 遠隔操作 | E2 の操作はすべてこの PC から行う（下の「遠隔操作」） | ユーザーの希望。AI（Claude）から起動・停止まで扱えるようにする |
| 電源オン | Wake-on-LAN（Talos の `EthernetConfig` で `wakeOnLan: [magic]`） | 追加の機器なしで電源オフから起動できる |
| ノードの IP | `192.168.210.13/24`、GW・DNS `192.168.210.254`、ホスト名 `talos-e2` | 入れ替え前の Proxmox と同じ固定 IP を引き継ぐ |
| SSD の割り方 | EPHEMERAL 上限 200GiB、残り（約730GiB）を `local-path` | /var（イメージ・ログ・etcd）には十分。PVC 側を広く取る |

## 遠隔操作（この PC から E2 を全部扱う）

| 操作 | 方法 |
|---|---|
| 状態・ログ | `talosctl health` / `logs` / `dashboard`、`kubectl get` |
| 起動 | Wake-on-LAN のマジックパケットを PowerShell から送る（`scripts/` に置く）。BIOS の WoL 有効化は初回だけ手作業で確認 |
| 停止・再起動 | `talosctl shutdown` / `talosctl reboot` |
| 設定・更新・作り直し | `talosctl apply-config` / `upgrade` / `reset`、手順は `docs/runbook.md` |

- Claude はこれらを**確認なしで実行してよい**（学習用で作り直せるため。ユーザーの決定）。実行したら結果を報告する。
- 固まって API が応答しないときだけ、手で電源を入れ直す（スマートプラグなどは使わない）。
- talosconfig・kubeconfig は PC の中だけに置き、リポジトリには入れない。

## 未決事項

- ~~LB の IP 範囲~~ → 192.168.210.240〜249 に決定（2026-11-30。DHCP は 100 番台を配っていた）
- ~~BIOS で WoL が有効か~~ → 2026-11-30 に電源オフ→WoL での起動を確認済み
- ~~サンプルアプリに何を使うか~~ → busybox の httpd と CGI のメモ帳（PVC に追記）に決定（2026-11-30、`kubernetes/apps/sample/`）
- ~~etcd バックアップを手動にするか、定期にするか~~ → M1 は手動（スクリプト）、M2 でタスクスケジューラの定期にする（[roadmap.md](roadmap.md) M2-4）

## 実装の手順（小さく分けた順番）

1. **操作 PC の準備**: talosctl・kubectl・helm・flux・sops・age を入れ、版を `talos/README.md` に記録する。age 鍵を作り `.sops.yaml` を置く。
2. **実機の確認**: BIOS 設定（USB 起動、セキュアブートの扱い）を確認する。Image Factory で `schematic.yaml`（amd-ucode）からイメージを作り、USB から起動して `talosctl get disks --insecure` と `get links --insecure` を実行する。結果を `docs/hardware.md` に書く。
3. **秘密と設定**: `talosctl gen secrets` を実行し、すぐに SOPS で暗号化する（平文は消す）。`talos/patches/*.yaml` を書き、`gen config` で controlplane.yaml を生成する。
4. **インストールとブートストラップ**: `apply-config --insecure` → `bootstrap` → `kubeconfig` を取得する。ノードが NotReady で止まるのを確認する。
5. **Cilium**: Gateway API の CRD を入れ、helm で Cilium をインストールする。ノードが Ready になるのを確認する。
6. **Flux**: Deploy Key で bootstrap し、`sops-age` Secret を作る。Cilium を HelmRelease で引き継ぐ。
7. **基盤**: local-path → cert-manager（CA）→ LB の IP プールと L2 → Gateway → metrics-server の順で入れる。
8. **監視**: kube-prometheus-stack を入れ、Grafana の HTTPRoute を作る。
9. **サンプルアプリ**: PVC・HTTPRoute・TLS を使うアプリを置く。
10. **etcd バックアップ**: スナップショットを取得し、復元の手順を runbook に書く。可能なら一度クラスタを作り直して試す。
11. **仕上げ**: `docs/runbook.md` を完成させ、README のチェックリストを更新する。

各手順の終わりにコミットする。コミット前に gitleaks で確認する。

## 検証方法（最後に通しで確かめる）

```powershell
talosctl -n <ノードIP> health                          # Talos とクラスタの健全性
kubectl get nodes -o wide                              # Ready、kube-proxy なし
cilium status                                          # 全部 OK
kubectl -n kube-system get ds kube-proxy               # 存在しないこと
flux check; flux get kustomizations -A                 # すべて Ready=True
kubectl get svc -A | Select-String LoadBalancer        # EXTERNAL-IP が LB 範囲から払い出されている
kubectl top nodes                                      # metrics-server が動いている
curl.exe -I https://grafana.home.arpa                  # CA を信頼した状態で 200/302
curl.exe -I https://sample.home.arpa                   # 200
kubectl -n sample delete pod -l app=sample; # 再作成後、書いたデータが残っていること
talosctl -n <ノードIP> etcd snapshot .\backup\etcd.snapshot  # ファイルができる
gitleaks git --no-banner                               # no leaks found
```

すべて通れば、マイルストーン1は完了です。仕上げとして、`talosctl reset` から runbook どおりに作り直し、同じ状態に戻ることを確かめます（学習の目的の「作り直せる」ことの確認）。

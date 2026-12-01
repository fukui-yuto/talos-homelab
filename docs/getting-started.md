# はじめに（読む順番と、自分の環境で動かすには）

## このリポジトリは何か

PC 1台に Talos Linux を入れて Kubernetes を動かし、その中身をすべてこのリポジトリに書いています。リポジトリを更新すると、クラスタの中の Flux が変更を読み取って自動で反映します（GitOps）。OS には SSH もシェルも無いため、手作業の変更は入りません。そのため、ノードを消しても約20分で同じ状態に作り直せます。

言葉が分からないときは [用語集](glossary.md) を見てください。

## 読む順番

| 順 | 文書 | 何が分かるか |
|---|---|---|
| 1 | [README](../README.md) の冒頭と「全体像」 | 何が動いているか（図とスクリーンショット） |
| 2 | この文書と [用語集](glossary.md) | 前提の知識と、再現するときに替えるもの |
| 3 | [design.md](design.md) | 最初の段階（M1: OS・ネットワーク・Flux・監視）の仕様と、11段の作業順 |
| 4 | [kubernetes/README.md](../kubernetes/README.md) | Flux が反映する順番（段）と、部品を足すときの決まり |
| 5 | [architecture.md](architecture.md) | 全部入れたあとの最終構成と、決めたことの理由 |
| 6 | [runbook.md](runbook.md) | 日々の操作・版上げ・復元・作り直しの手順 |
| 7 | [roadmap.md](roadmap.md) と [Wiki](../.claude/wiki/index.md) | 何を学ぼうとしたか、実際にどこでつまずいたか |

Kubernetes 自体が初めてなら、先に公式の [Kubernetes の基本](https://kubernetes.io/ja/docs/tutorials/kubernetes-basics/) を一通り読むと、この先が読みやすくなります。

## 用意するもの

| もの | このリポジトリの例 | 備考 |
|---|---|---|
| Kubernetes を動かす PC | BOSGAME E2（4コア・メモリ 32GB・NVMe 1TB） | メモリの上限の合計は、観測で約1.9GiB、セキュリティで約2.1GiB、Ollama で 6GiB（[architecture 4.9](architecture.md#49-priorityclass-と資源の方針)）。最初の段階（M1）だけならずっと少なくて済む |
| 操作用の PC | Windows 11（PowerShell 7） | スクリプトは PowerShell で書いている。macOS・Linux では手順のコマンドを読み替える |
| USB メモリ | 最初のインストール用 | 既存の Linux があれば kexec で不要にできる（[Wiki](../.claude/wiki/patterns/kexec-remote-install.md)） |
| GitHub のアカウント | 自分のリポジトリ（このリポジトリのフォーク） | Flux が読みに行く先 |
| 有線 LAN と固定 IP | ノード `192.168.210.13` | ルーターの DHCP の範囲外の IP を選ぶ |

操作 PC に入れるツールと版は [talos/README.md](../talos/README.md#操作-pcwindowsのツールと版) にあります。

## 自分の環境で動かすときに替えるもの

このリポジトリには、作者の家の LAN の IP アドレスと作者の鍵がそのまま書いてあります。フォークして使うときは、次を自分の値に替えてください。

### 1. 秘密と鍵（必ず作り直す）

作者の age の秘密鍵が無いと、リポジトリの `*.sops.yaml` は復号できません。自分の鍵で作り直します。

1. `age-keygen` で鍵を作り、`.sops.yaml` の `age:` の公開鍵（`age1...`）を2か所とも自分のものに替える。
2. `talos/secrets.sops.yaml` を `talosctl gen secrets` で作り直し、`sops -e -i` で暗号化する。
3. Kubernetes の秘密（`git ls-files '*.sops.yaml'` で一覧が出る。Grafana の管理者と、S3 の認証情報が2か所）も、自分の値で作り直して暗号化する。
4. Flux 用の Deploy Key を自分のリポジトリに登録する（[runbook 5.1](runbook.md#51-flux-を入れ直す-2026-11-30pat-なし)）。

### 2. ネットワークの値

| 値 | 場所 |
|---|---|
| ノードの IP・ゲートウェイ・DNS | `talos/patches/network.yaml` |
| ノードの IP（スクリプト側） | `scripts/node.ps1`・`gen-config.ps1`・`cluster-status.ps1`・`etcd-backup.ps1` の `$NodeIp` / `$node` |
| Wake-on-LAN の MAC アドレスとブロードキャスト | `scripts/node.ps1` の `$Mac`・`$Broadcast` |
| LoadBalancer に払い出す IP の範囲 | `kubernetes/infrastructure/configs/cilium/lb-ipam.yaml` |
| 入口（Gateway）の IP | `kubernetes/infrastructure/configs/gateway/gateway.yaml` |
| LAN 向け DNS の IP と転送先 | `kubernetes/platform/dns/coredns.yaml` |
| バックアップ先の S3（操作 PC の IP） | `kubernetes/data/configs/velero/backupstoragelocation.yaml`、`kubernetes/data/configs/gatus/objectstore.yaml`・`gatus.yaml` |

IP がほかに残っていないかは、`git grep 192.168.210` で探せます（`kubernetes/apps/lab/` は Flux の対象外の実験なので無視してよい）。

### 3. 機材に合わせるもの

- `talos/schematic.yaml`: CPU のマイクロコード（AMD なら `amd-ucode`、Intel なら `intel-ucode`）と NIC のファームウェア。NVMe のカーネル引数は Crucial P2 の不具合への対策なので、ほかの SSD なら外してよい（[hardware.md](hardware.md)）。
- `talos/patches/` のディスク名やネットワークのインターフェース名。メンテナンスモードで `talosctl get disks --insecure`・`get links --insecure` を実行して確かめる。

### 4. リポジトリの場所

- `kubernetes/clusters/homelab/flux-system/gotk-sync.yaml` の `url:` を自分のリポジトリにする。
- README のバッジ（`fukui-yuto/talos-homelab`）も必要なら替える。

## 始め方

1. 上の「替えるもの」を済ませる。
2. [design.md の実装の手順](design.md#実装の手順小さく分けた順番) を1から順に進める。各段の終わりに確かめ、コミットする。
3. M1 が終わったら、`kubernetes/clusters/homelab/` の段を1つずつ有効にして足していく。全部を一度に入れると、どこで失敗したか分かりにくくなる。
4. 動いたら [runbook 5](runbook.md#5-作り直すゼロから同じ状態へ-2026-12-01-データ込み約20分半) の手順で一度作り直し、同じ状態に戻ることを確かめる。

クローンしたら、まず `pwsh scripts/setup-hooks.ps1` で秘密の流出を止めるフックを有効にしてください（gitleaks が必要）。

## 困ったとき

- 症状から見る場所は [runbook 8](runbook.md#8-困ったとき症状--見る所) にまとめています。
- 実際に起きた問題と対処は [Wiki の目次](../.claude/wiki/index.md) にあります。同じ症状が載っていることが多いです。

# talos-homelab

[![validate](https://github.com/fukui-yuto/talos-homelab/actions/workflows/validate.yml/badge.svg)](https://github.com/fukui-yuto/talos-homelab/actions/workflows/validate.yml)
[![secret-scan](https://github.com/fukui-yuto/talos-homelab/actions/workflows/secret-scan.yml/badge.svg)](https://github.com/fukui-yuto/talos-homelab/actions/workflows/secret-scan.yml)

ミニPC 1台に [Talos Linux](https://www.talos.dev/) を入れて Kubernetes を動かす、学習用ホームラボの構成リポジトリです。
Flux（GitOps）がこのリポジトリを見てクラスタに反映します。**ノードを消してから全部が元どおりに動くまで約20分**で作り直せることを、実機で確かめています。

## 全体像

```mermaid
flowchart LR
  subgraph PC["Windows PC（操作端末）"]
    tc["talosctl / kubectl / flux"]
    age["age の秘密鍵"]
    bk["etcd スナップショット"]
  end
  gh[("GitHub<br/>このリポジトリ")]
  subgraph E2["BOSGAME E2 — Talos Linux 1.14（シングルノード）"]
    direction TB
    flux["Flux<br/>（読み取り専用 Deploy Key、SOPS 復号）"]
    subgraph infra["基盤"]
      cilium["Cilium<br/>kube-proxy なし・LB-IPAM・L2"]
      gw["Gateway API<br/>*.home.arpa :443"]
      cm["cert-manager<br/>自己署名 CA"]
      lp["local-path<br/>Talos のユーザーボリューム"]
    end
    mon["kube-prometheus-stack<br/>Prometheus・Grafana"]
    app["サンプルアプリ<br/>PVC＋HTTPRoute"]
  end
  browser["LAN のブラウザ"]

  tc -- "machine config（API のみ、SSH なし）" --> E2
  tc -- "git push" --> gh
  gh -- "pull（1分ごと）" --> flux
  flux --> infra & mon & app
  browser -- "https://grafana.home.arpa<br/>https://sample.home.arpa" --> gw
  gw --> mon & app
  cm -. "ワイルドカード証明書" .-> gw
  E2 -. "talosctl etcd snapshot" .-> bk
```

![Grafana のクラスタ全体のダッシュボード](docs/images/grafana-cluster.png)

## 見どころ（実機で起きた問題と解き方）

| 問題 | 原因 | 解き方 | 記録 |
|---|---|---|---|
| etcd が Preparing のまま進まず、XFS が壊れる | Crucial P2（NVMe）が WRITE_ZEROES でタイムアウトする | Image Factory の schematic にカーネル引数を足したイメージで入れ直した | [Wiki](.claude/wiki/patterns/crucial-p2-write-zeroes.md) |
| USB メモリなしで OS を入れ替えたい | Talos はメンテナンスモードで起動する必要がある | 既存の Linux から Talos の kernel/initramfs を kexec で起動した | [Wiki](.claude/wiki/patterns/kexec-remote-install.md) |
| 作り直したら起動しない・ノードを見失う | 素の `talosctl reset` はブート領域まで消す。STATE を消すと固定 IP の設定も消える | 消すパーティションをラベルで指定し、DHCP の IP をポート 50000 で探す | [runbook 5](docs/runbook.md#5-作り直すゼロから同じ状態へ-2026-11-30約20分) |
| Flux の Deploy Key が PAT の失効で止まる心配 | `flux bootstrap github` の Deploy Key は PAT にひもづく | 自前の SSH 鍵を読み取り専用の Deploy Key にし、PAT を使わずに入れ直す方式にした | [runbook 5.1](docs/runbook.md#51-flux-を入れ直す-2026-11-30pat-なし) |
| metrics-server に `--kubelet-insecure-tls` を使いたくない | kubelet の証明書が自己署名 | `serverTLSBootstrap` と CSR の自動承認で、kubelet の証明書をクラスタの CA で発行した | [talos/patches/common.yaml](talos/patches/common.yaml) |

ほかにも、壊して確かめた運用の手順があります。

- etcd をスナップショットから復元する（約6分）: [runbook 4.2](docs/runbook.md#42-etcd-から復元する-2026-11-30)
- PVC のデータが Pod を消しても残ることを確かめる: [サンプルアプリ](kubernetes/apps/sample/app.yaml)

## 機材と構成

| 項目 | 内容 |
|---|---|
| 本体 | BOSGAME E2（Ryzen 5 3550H 4コア8スレッド、メモリ 32GB、NVMe 1TB）。詳しくは [docs/hardware.md](docs/hardware.md) |
| 構成 | シングルノード（コントロールプレーン兼ワーカー）、固定 IP `192.168.210.13` |
| 基盤 | Talos 1.14 / Kubernetes 1.37 / Cilium（kube-proxy なし、LB-IPAM、Gateway API）/ Flux ＋ SOPS / cert-manager / local-path / kube-prometheus-stack |
| 入口 | `https://*.home.arpa`（Gateway `192.168.210.240`、自己署名 CA）。家の LAN 内だけ |

## ドキュメント

| 文書 | 内容 |
|---|---|
| [docs/architecture.md](docs/architecture.md) | **最終構成の仕様**（到達目標、各層の構成、決定事項、版の一覧） |
| [docs/roadmap.md](docs/roadmap.md) | 学ぶこと（2026年の動向）と、今後の作業の予定・完了の条件 |
| [docs/design.md](docs/design.md) | マイルストーン1（基盤）の仕様と実装の手順 |
| [docs/runbook.md](docs/runbook.md) | 運用の手順（電源、変更、版上げ、バックアップと復元、作り直し、困ったとき） |
| [docs/hardware.md](docs/hardware.md) | 機材の調査結果と NVMe の不具合への対策 |
| [talos/README.md](talos/README.md) | 操作 PC のツールと版、Image Factory、SOPS、設定の生成と適用 |
| [kubernetes/README.md](kubernetes/README.md) | Flux の段の分け方と、部品を足すときの決まり |
| [.claude/wiki/index.md](.claude/wiki/index.md) | 作業で起きた問題・原因・対処の記録 |

## ディレクトリ

```
docs/                       仕様・ロードマップ・手順書・機材メモ
talos/                      Image Factory のスキーマ、machine config のパッチ、暗号化した秘密
kubernetes/clusters/        Flux の入口（段ごとの Kustomization）
kubernetes/infrastructure/  CNI・ストレージ・証明書・Gateway など基盤
kubernetes/monitoring/      監視
kubernetes/apps/            アプリケーション
scripts/                    この PC から使うスクリプト（電源操作、設定の生成、etcd のバックアップ、検査）
```

## 秘密情報の扱い

このリポジトリは公開しています。`talosctl gen secrets` / `gen config` で作られる
`secrets.yaml`・`controlplane.yaml`・`worker.yaml`・`talosconfig`・`kubeconfig` は
`.gitignore` で除外しており、コミットしません。リポジトリに置く秘密は SOPS（age）で
暗号化したもの（`*.sops.yaml`）だけです。

外部の SaaS のトークンやパスワードが入らないよう、次の4段で止めています
（ラボ内の IP アドレスなどは公開して問題ない前提です）。

| 段 | 仕組み | 止めるもの |
|---|---|---|
| コミット前 | `.githooks/pre-commit` → `scripts/check-secrets.sh` | 秘密のファイル名・平文の `kind: Secret`・未暗号化の `*.sops.yaml`・Talos の生成設定・秘密鍵・gitleaks（`.gitleaks.toml`） |
| push 前 | `.githooks/pre-push` | 送るコミットすべてに同じ検査（フックを飛ばしたコミットも止める） |
| GitHub Actions | `.github/workflows/secret-scan.yml` | 全履歴に同じ検査（push・PR・毎週） |

マニフェストは `.github/workflows/validate.yml` で、Flux の各入口を `kustomize build` して `kubeconform`（strict、CRD は CRDs-catalog のスキーマ）で検査しています。手元では `bash scripts/validate-manifests.sh` で同じ検査ができます。
| GitHub | secret scanning と push protection | 既知の SaaS トークンを含む push を GitHub 側で拒否 |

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

その先（マイルストーン2〜8: 自動更新・観測・セキュリティ・バックアップ・外からのアクセス・新機能・AI）は [docs/roadmap.md](docs/roadmap.md)。

## ライセンス

[MIT](LICENSE)

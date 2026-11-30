# talos-homelab

ミニPC 1台に [Talos Linux](https://www.talos.dev/) を入れて Kubernetes を動かす、学習用ホームラボの構成リポジトリです。
Flux（GitOps）がこのリポジトリを見てクラスタに反映します。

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
scripts/                    この PC から使う PowerShell（電源操作、設定の生成）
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

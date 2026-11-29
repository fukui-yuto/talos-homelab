# talos-homelab

ミニPC 1台に [Talos Linux](https://www.talos.dev/) を入れて Kubernetes を動かすホームラボの構成リポジトリです。

## 機材

| 項目 | 内容 |
|---|---|
| 本体 | BOSGAME E2 |
| CPU | AMD Ryzen 5 3550H（4コア8スレッド） |
| メモリ | 32GB |
| 構成 | シングルノード（コントロールプレーン兼ワーカー） |

## ディレクトリ

```
docs/                       手順書・設計メモ
talos/patches/              talosctl gen config に当てる machine config パッチ
kubernetes/infrastructure/  CNI・ストレージ・Ingress など基盤
kubernetes/apps/            アプリケーション
```

## 秘密情報の扱い

このリポジトリは公開しています。`talosctl gen secrets` / `gen config` で作られる
`secrets.yaml`・`controlplane.yaml`・`worker.yaml`・`talosconfig`・`kubeconfig` は
`.gitignore` で除外しており、コミットしません。リポジトリに置く必要がある秘密は
SOPS などで暗号化したもの（`*.sops.yaml`）だけにします。

## 進め方

1. [x] 構成方針を決める（[docs/design.md](docs/design.md)）
2. [ ] Talos のインストールメディアを作り、E2 に入れる
3. [ ] machine config を生成してクラスタを立ち上げる
4. [ ] CNI・ストレージ・Ingress を入れる
5. [ ] GitOps で管理する

## ライセンス

[MIT](LICENSE)

# 用語集

このリポジトリの文書によく出る言葉を、1〜2行で説明します。詳しい使い方はリンク先の公式ドキュメントを見てください。

## 土台（OS とクラスタ）

| 用語 | 説明 |
|---|---|
| Kubernetes（k8s） | コンテナで動くアプリを、宣言した状態（「この Pod を1つ動かす」など）に保ち続ける仕組み。ここでは PC 1台で動かしている |
| [Talos Linux](https://www.talos.dev/) | Kubernetes を動かすためだけの Linux。SSH もシェルも無く、すべて API（`talosctl`）と設定ファイルで操作する。手で設定を変えられないので、毎回同じ状態に作り直せる |
| machine config | Talos の設定ファイル（YAML）。ネットワークやディスクなど OS の設定はすべてここに書く。このリポジトリでは差分を `talos/patches/` に置いている |
| Image Factory | Talos の公式サービス。拡張（CPU のマイクロコードなど）やカーネル引数を足した OS イメージを作ってくれる。中身は `talos/schematic.yaml` |
| メンテナンスモード | 設定がまだ無い Talos が待っている状態。ここに machine config を送るとインストールが始まる |
| シングルノード | 1台のマシンが、クラスタを管理する役（コントロールプレーン）とアプリを動かす役（ワーカー）を兼ねる構成 |
| etcd | Kubernetes の状態をすべて保存しているデータベース。スナップショットを取っておけば、クラスタを前の状態に戻せる |
| Pod / namespace | Pod はコンテナを動かす最小単位。namespace は Pod などを用途ごとに分けるための区切り |
| PV / PVC | Pod が消えても残る保存領域（PersistentVolume）と、その要求（PersistentVolumeClaim）。ここでは local-path で SSD 上のフォルダを使う |
| CRD | Kubernetes に新しい種類のリソースを足す仕組み。Flux や cert-manager などは CRD で自分用のリソースを持つ |
| Helm / チャート | Kubernetes のアプリをまとめて入れる道具（Helm）と、その配布単位（チャート） |

## GitOps（Git から自動で反映する）

| 用語 | 説明 |
|---|---|
| GitOps | クラスタのあるべき姿を Git に書き、ツールがそれに合わせ続ける運用。手で `kubectl apply` しない |
| [Flux](https://fluxcd.io/) | GitOps のツール。このリポジトリを1分ごとに見て、変更をクラスタに反映する |
| Kustomization（Flux の） | Flux が「このフォルダをこの順で反映する」と決める単位。基盤 → 観測 → 守り → … の段に分けている（[kubernetes/README.md](../kubernetes/README.md)） |
| HelmRelease | Flux で Helm のチャートを入れるときの宣言 |
| OCI / chartRef | チャートをコンテナイメージと同じ形（OCI）で取ってくる方式。`chartRef` で参照する |
| Deploy Key | 1つのリポジトリだけに使える SSH 鍵。Flux はこれで読み取り専用でリポジトリを取る |
| [SOPS](https://getsops.io/) / age | 秘密の値をファイルの中で暗号化する道具（SOPS）と、その暗号の鍵（age）。暗号化した `*.sops.yaml` だけを Git に置き、Flux がクラスタ内で復号する |
| Renovate | 使っているツールやチャートの新しい版を見つけ、更新の PR を作るボット |
| vendor 化 | 外部から取ってくるマニフェストを、リポジトリの `vendor/` に取り込んでおくこと。取得の失敗で止まらなくなる |

## ネットワーク

| 用語 | 説明 |
|---|---|
| CNI / [Cilium](https://cilium.io/) | Pod どうしをつなぐネットワークの部品（CNI）。ここでは eBPF で動く Cilium を使う |
| kube-proxy なし | 通常の Kubernetes が持つ通信の振り分け役を、Cilium に置き換えた構成 |
| LB-IPAM / L2 | `LoadBalancer` 型の Service に家の LAN の IP を払い出し（LB-IPAM）、その IP を LAN に知らせる（L2 アナウンス）仕組み |
| Gateway API | ブラウザからの HTTPS をアプリに振り分ける仕組み。Ingress の後継。`Gateway` が入口、`HTTPRoute` が振り分けの規則 |
| `home.arpa` | 家庭内ネットワーク用に予約されたドメイン名。インターネットには出ない |
| 自己署名 CA | 自分で作った証明書の発行元。cert-manager がこれで HTTPS の証明書を発行する。ブラウザに信頼させる手順は [runbook 6.2](runbook.md#62-自己署名-ca-を信頼する-) |
| NetworkPolicy（既定拒否） | Pod の通信を許可制にする規則。何も書かなければ通さず、必要な通信だけを許可する |

## 観測（何が起きているかを見る）

| 用語 | 説明 |
|---|---|
| メトリクス / ログ / トレース | 数値の推移（CPU 使用率など）、出力された文章、1つのリクエストが通った経路と時間。観測の3本柱 |
| Prometheus / Grafana | メトリクスを集める（Prometheus）、グラフで見る（Grafana） |
| Alertmanager | Prometheus の警告（アラート）を通知先に送る |
| Alloy / Loki | ログを集めて送る（Alloy）、ためて検索する（Loki） |
| OBI / Tempo | アプリを書き換えずに eBPF でトレースを取る（OBI）、ためて検索する（Tempo） |
| eBPF | Linux のカーネル内で小さなプログラムを安全に動かす仕組み。Cilium・OBI・Tetragon が使う |
| Headlamp | Kubernetes の中身をブラウザで見る画面 |

## 守り（セキュリティ）

| 用語 | 説明 |
|---|---|
| Pod Security | Pod に危ない設定（root で動く、ホストを覗くなど）をさせない Kubernetes 標準の規則 |
| VAP / MAP | ValidatingAdmissionPolicy と MutatingAdmissionPolicy。Kubernetes 標準の、作成時に中身を検査・書き換える規則（例: `latest` タグの禁止） |
| Kyverno | ポリシーのツール。リソースの自動生成やイメージの署名の検証など、VAP/MAP でできないことに使う |
| Trivy Operator | 動いているイメージの脆弱性（CVE）を調べて一覧にする |
| Tetragon | eBPF で、Pod の中で実行されたコマンドなどを記録する |
| CVE | 公開された脆弱性の番号 |

## データとバックアップ

| 用語 | 説明 |
|---|---|
| S3 | ファイルを置くための API の形式。ここでは操作 PC 上で `rclone serve s3` を動かして使う |
| CloudNativePG（CNPG） | PostgreSQL を Kubernetes で動かす仕組み。WAL を S3 に送り続け、指定した時刻の状態に戻せる |
| WAL | PostgreSQL の変更の記録。これを順に再生すると、好きな時点に戻せる |
| Velero / Kopia | PVC の中身を S3 にバックアップする（Velero）。実際のファイルのコピーは Kopia が行う |

## このリポジトリ固有の言葉

| 用語 | 説明 |
|---|---|
| E2 | Kubernetes を動かしているミニPC（BOSGAME E2）。ノード名は `talos-e2` |
| 操作 PC / この PC | E2 を操作する Windows PC。talosctl・kubectl を使い、S3 とバックアップの保存先も兼ねる |
| M1〜M8 | 作業の段階（マイルストーン）。内容は [roadmap.md](roadmap.md) |
| Wiki | 作業で起きた問題・原因・対処の記録（[.claude/wiki/index.md](../.claude/wiki/index.md)）。`patterns/` が整理した要点、`raw/` が作業中のメモ |
| MCP | AI（Claude など）が外部のツールを使うための約束事。ここでは読み取り専用でクラスタを調べさせている |

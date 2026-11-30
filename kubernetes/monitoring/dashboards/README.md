# Grafana のダッシュボード

JSON を ConfigMap（ラベル `grafana_dashboard: "1"`、名前空間 `monitoring`）にして、Grafana のサイドカーが読み込む。
フォルダは ConfigMap の注釈 `grafana_folder` で決まる。Grafana を作り直しても Git から戻る。
画面で編集しても保存されない（直したいときは JSON を書き換えて push する）。

ノードと Kubernetes 全体のダッシュボードは kube-prometheus-stack の既定のもの（フォルダ `Kubernetes`）を使い、ここには置かない。

## 出典と版

外部の JSON は取り込み（vendor）済み。実行時に grafana.com や GitHub へ取りに行かない。

| ファイル | 出典 | 版 | 手を加えた所 |
|---|---|---|---|
| `homelab/homelab-overview.json` | 自作 | — | — |
| `flux/flux-cluster.json`<br>`flux/flux-control-plane.json` | [fluxcd/flux2-monitoring-example](https://github.com/fluxcd/flux2-monitoring-example) `monitoring/configs/dashboards/cluster.json`・`control-plane.json` | コミット `7ab65dc8b90f7a6751d88f18bbb4e1bee33bf334`（2026-03-06） | なし |
| `cilium/cilium-agent.json`<br>`cilium/cilium-operator.json`<br>`cilium/hubble.json`<br>`cilium/hubble-network-overview-namespace.json`<br>`cilium/hubble-dns-namespace.json` | Cilium の Helm チャート `cilium/cilium` の `files/{cilium-agent,cilium-operator,hubble}/dashboards/` | チャート 1.20.5 | なし（ファイル名だけ変更） |
| `cert-manager/cert-manager-overview.json` | [imusmanmalik/cert-manager-mixin](https://github.com/imusmanmalik/cert-manager-mixin) `dashboards/cert-manager-overview.json` | タグ `v1.6.0`（`a5f74ad`） | jsonnet で既定の設定（単一クラスタ）のまま描画し、名前が空の隠し変数（`label_values(..., )` という不正な式）を消した |

Flux のダッシュボードが使う `gotk_resource_info` は kube-state-metrics の customResourceState で出す
（`kube-prometheus-stack/helmrelease.yaml` の `kube-state-metrics:`。同じ example の `kube-state-metrics-config.yaml` から取り込み）。

Cilium のダッシュボードをチャートに作らせない（`dashboards.enabled` を使わない）のは、Cilium は infrastructure 段で
`monitoring` 名前空間より先に入るため（作り直しのときに名前空間が無くて失敗する）。

## 更新の手順

- Cilium の版を上げたとき: 新しい版のチャートを `helm pull cilium/cilium --version <版> --untar` し、`files/*/dashboards/*.json` を上の表の名前で上書きする。
- Flux: example の最新コミットの JSON と `kube-state-metrics-config.yaml` を見比べ、表のコミットを書き換える。
- cert-manager: mixin のタグを取得し、`jsonnet -J <mixin> -m <出力先> <mixin>/lib/dashboards.jsonnet` で描画してから、名前が空の変数を消す。
- 自作の概要: Grafana で直して「Export → JSON」した内容で `homelab/homelab-overview.json` を置き換えてもよい（データソースは変数 `${datasource}` のままにする）。

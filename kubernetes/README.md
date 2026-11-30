# kubernetes/

Flux がこのフォルダを見て、クラスタに反映する。手で `kubectl apply` せず、ここを編集して push する（手順は [docs/runbook.md 2.1](../docs/runbook.md#21-kubernetes-側flux-経由-)）。

## 段の分け方

`clusters/homelab/` にある Flux の Kustomization が入口。段ごとに前の段の完了を待つ（`dependsOn`）。

```
flux-system（bootstrap が作る。自分自身と clusters/homelab/ を反映）
  └─ infrastructure            → infrastructure/controllers/  CRD とコントローラー（Helm チャートなど）
       └─ infrastructure-configs → infrastructure/configs/      上の CRD を使う CR（LB プール、Gateway、ClusterIssuer …）
            ├─ monitoring        → monitoring/                  kube-prometheus-stack など
            └─ apps              → apps/                        アプリ
```

- CRD と、その CRD を使う CR を同じ段に置かない（CRD がまだ無いと apply が失敗するため。2段に分けた理由）。
- どの段も `prune: true`（ここから消したものはクラスタからも消える）、`wait: true`、SOPS の復号つき（`sops-age`）。

| フォルダ | 中身（2026-11-30） |
|---|---|
| `clusters/homelab/flux-system/` | Flux 本体（`flux bootstrap` の生成物。手で編集しない） |
| `clusters/homelab/*.yaml` | 段ごとの Flux Kustomization |
| `infrastructure/controllers/` | cilium、gateway-api（CRD）、local-path、cert-manager、metrics-server |
| `infrastructure/configs/` | cilium（LB プール・L2）、cert-manager（CA）、gateway |
| `monitoring/` | kube-prometheus-stack（Grafana は `https://grafana.home.arpa`） |
| `apps/` | sample（PVC に保存するメモ帳、`https://sample.home.arpa`） |

## 部品を足すとき

1. 段を決める（コントローラーなら `infrastructure/controllers/`、その設定なら `infrastructure/configs/`、アプリなら `apps/`）。
2. `<段>/<部品名>/` を作り、中に `kustomization.yaml` と、必要なら `namespace.yaml`・`helmrepository.yaml`・`helmrelease.yaml` を置く。既存の cert-manager がひな形になる。
3. 段の `kustomization.yaml` の `resources` に `<部品名>` を足す。
4. 版は必ず固定する（Helm チャートは `version`、Kustomize のリモートは `?ref=`）。公開から7日未満の版は使わない。
5. namespace には Pod Security の段階をラベルで明示する（緩めるときは理由をコメントに書く）。
6. 外に出すものは HTTPRoute で Gateway `gateway/homelab` の `https` リスナーにつなぐ（ホスト名は `<名前>.home.arpa`、hosts にも足す）。
7. `kubectl kustomize <段のフォルダ>` で展開できるか確かめ、gitleaks を通してコミットする。

## 秘密

- `*.sops.yaml` という名前にして `sops -e -i <ファイル>` で暗号化する（`data` / `stringData` だけが暗号化される。ルールはリポジトリ直下の `.sops.yaml`）。
- 例: `monitoring/kube-prometheus-stack/grafana-admin.sops.yaml`
- 平文のファイルを一度でも作ったら、コミットする前に消えていることを `git status` で確かめる。

## 確かめるコマンド

```powershell
flux get kustomizations -A
flux get helmreleases -A
flux reconcile kustomization <名前> --with-source
kubectl kustomize kubernetes\infrastructure\controllers | Select-Object -First 20
```

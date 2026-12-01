# HelmRelease を chart.spec から chartRef（OCI）に替える

- 種別: 手順
- 根拠: raw/2026-12-01-gateway-api-1.7.md（cert-manager・kube-prometheus-stack）、raw/2026-12-01-lab.md（M7 の実験）

## 問題
HelmRepository のチャートを公式の OCI に移したい。事前の `kubectl apply --dry-run=server` が「either chart or chartRef must be set」で拒否される。

## 原因
クライアント側の apply は既存の `spec.chart` を消さずに `chartRef` を足すので、両方ある状態として CEL の検証に落ちる。Flux は server-side apply（フィールドの持ち主は kustomize-controller）なので、本番では `chart` が消えて通る。

## 対処
1. `helm show chart oci://<url> --version <tag>` でタグの実在を確かめる。
2. `ocirepository.yaml`（`ref.tag` と `layerSelector: {mediaType: application/vnd.cncf.helm.chart.content.v1.tar+gzip, operation: copy}`）を作り、HelmRelease の `chart:` を `chartRef: {kind: OCIRepository, name: ...}` に替え、helmrepository.yaml を消す。版は据え置きにする（版上げと同時にしない）。
3. dry-run は `kubectl apply --server-side --field-manager=kustomize-controller --dry-run=server -f helmrelease.yaml`。
4. 反映後: 「Helm upgrade succeeded ... .vN」で同じリリースのまま更新され、古い HelmChart は helm-controller が消す。チャート名が変わる場合だけアンインストールが起きる（`upgrade.chartNameChangeStrategy`）。
5. 注意: chartRef では values と版を同じコミットで変えると一時的に失敗することがある。大きな版上げは分けて入れる。

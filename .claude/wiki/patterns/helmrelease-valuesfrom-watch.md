# HelmRelease の valuesFrom の ConfigMap を変えても、すぐ反映されない

- 種別: 失敗
- 問題: values.yaml（configMapGenerator で作った ConfigMap を valuesFrom で読む形）を変えて push した。Kustomization は Ready になったのに、Helm の upgrade が起きず、Pod も古い設定のままだった（例: Cilium の metrics の Service が出ない）。
- 原因: helm-controller は、参照している ConfigMap や Secret の変更を、既定では監視していない。次に動くのは HelmRelease の `spec.interval`（ここでは 30m）が来たとき。
- 対処:
  - ConfigMap に `reconcile.fluxcd.io/watch: Enabled` のラベルを付ける（kustomize の generatorOptions.labels）。
  - すぐ反映させたいときは `flux reconcile hr <名前> -n <ns>`。
  - 反映されたかは、`kubectl get hr <名前> -o jsonpath='{.status.history[0].version}'` の版が上がったかで確かめる。
- 根拠: raw/2026-12-01-ui-hardening.md。Flux の docs（guides/helmreleases「Reacting immediately to changes in referenced Secrets and ConfigMaps」）。

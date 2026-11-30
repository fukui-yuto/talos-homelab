# Flux Operator: FluxInstance を作らずに ResourceSet だけ安全に試す

- 種別: 手順 / 知見
- 問題: bootstrap（gotk-components.yaml）方式の Flux を壊さずに、Flux Operator の ResourceSet を試したい。
- 原因（懸念と確認結果）:
  - Operator のチャート 0.63.1 の CRD は `fluxcd.controlplane.io` の4つ（FluxInstance・FluxReport・ResourceSet・ResourceSetInputProvider）だけ。source/kustomize/helm.toolkit の CRD は含まないので、既存の Flux の CRD と衝突しない。
  - Operator は FluxInstance を見つけたときだけ Flux 本体を入れ直す。FluxInstance が無ければ flux-system に何もしない（Flux の15段は前後で Ready のまま）。
  - ResourceSet は Operator 自身が reconcile する（Flux の Kustomization 不要）。生成物には `resourceset.fluxcd.controlplane.io/name|namespace` ラベルが付き、`status.inventory` に一覧が残る。
- 対処（実験の手順）:
  - `helm install flux-operator oci://ghcr.io/controlplaneio-fluxcd/charts/flux-operator --version 0.63.1 -n flux-operator`（`web.enabled=false` で UI と NetworkPolicy を省く）。FluxInstance は作らない。
  - ResourceSet（`spec.inputs` の配列、`spec.resources` の `<< inputs.tenant >>` で展開）で Namespace と ConfigMap を2組生成 → 約15秒で Ready。
  - input を1件消して apply → その組の Namespace と ConfigMap が prune された。ResourceSet 自体を delete → 残りも全部 prune。
  - 後始末: `helm uninstall` では CRD が残る（resource policy: keep）。`kubectl delete crd` を4つ手で。
- 今の方式との違い・移行の利点（調べた範囲、移行はしない）:
  - bootstrap は `flux bootstrap` が出す YAML を Git に置く方式で、アップグレードは再 bootstrap。Operator は FluxInstance（版・コンポーネント・同期元）を宣言し、Operator が Flux 本体の更新・設定の差を見張る。
  - ResourceSet は「テナントごとに Namespace・RBAC・Kustomization を量産」「PR ごとのプレビュー環境（ResourceSetInputProvider）」に向く。1台・1人の今の構成では利点は小さい。
- 確かめた版: flux-operator 0.63.1（2026-11-22 公開）、Flux 2.10.1、Kubernetes 1.37.1。
- 根拠: raw/2026-12-01-lab2.md、kubernetes/apps/lab/flux-operator/

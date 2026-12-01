# Flux の Alert が一部の HelmRelease の失敗を通知しない

- 種別: 失敗
- 問題: Flux の Alert `flux-errors` は HelmRelease の失敗を通知するはずだったが、observability・velero・kyverno・tetragon・trivy-system・cnpg-system・obi の HelmRelease は対象外だった。
- 原因: Alert の `eventSources` の `name: "*"` は、`namespace` を省くと Alert と同じ namespace（flux-system）だけを指す。HelmRelease は各 namespace にあるので、namespace ごとに書く必要がある。最初に書いた4つ（monitoring・headlamp・cert-manager・kube-system）のあと、M3〜M5 で増えた namespace を足し忘れていた。
- 対処:
  - HelmRelease を置く namespace ごとに `- kind: HelmRelease / name: "*" / namespace: <ns>` を足す。
  - 抜けの確かめ方: `kubectl get helmrelease -A --no-headers | awk '{print $1}' | sort -u` と Alert の `spec.eventSources` を比べる。
  - 届くかの確かめ方: 存在しないパスを指す Kustomization を一時的に作り、通知が来たら消す。
- 根拠: raw/2026-12-01-hardening2.md。

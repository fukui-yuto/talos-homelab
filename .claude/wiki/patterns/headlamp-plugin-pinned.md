# Headlamp のプラグインを版とハッシュで固定して入れる

- 種別: 手順
- 問題: Headlamp に Flux プラグインを入れたい。ただし、公式のプラグインイメージは更新が遅れている。プラグインマネージャーは、起動のたびに npm と latest のイメージで取ってくるため、版が固定できない。
- 原因: プラグインの正式な配布物は、GitHub のリリースにある tarball（Artifact Hub の archive-url）。
- 対処:
  - init コンテナ（alpine はダイジェストで固定）で `wget` → `sha256sum -c` → `tar xzf` を順に行い、emptyDir の /headlamp/plugins に展開する。
  - URL とハッシュは、Artifact Hub の `headlamp/plugin/archive-url` と `archive-checksum`（API: https://artifacthub.io/api/v1/packages/headlamp/headlamp-plugins/headlamp_flux）から取る。
  - 既定拒否の名前空間では、github.com と release-assets.githubusercontent.com への 443 を toFQDNs で許し、DNS の L7 ルールも付ける。
  - 確認は `kubectl -n headlamp logs deploy/headlamp -c install-flux-plugin` に OK が出ることと、`/plugins` の応答に flux が含まれること。
- 根拠: raw/2026-12-01-ui-hardening.md（8683c93、既定拒否のあとに再起動しても OK）。kubernetes/monitoring/headlamp/helmrelease.yaml。

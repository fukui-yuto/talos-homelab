# Wiki 作業ログ

- 2026-11-29: Wikiを作成

- 2026-11-29: リポジトリ作成。spec-interview で構成を決定し docs/design.md にまとめた（Cilium kube-proxyなし / Flux+SOPS(age) / local-path on UserVolume / Gateway API+cert-manager 自己署名CA / 固定IPは公開 / etcdバックアップはWindowsへ）。
- 2026-11-29: 実装手順1（ツール導入・age 鍵・.sops.yaml）。パターン sops-path-regex-windows を追加。
- 2026-11-30: 実装手順2（実機確認）。kexec で USB なしに Talos のメンテナンスモードを起動。遠隔操作の方針を design.md に追加。パターン kexec-remote-install / powershell-empty-arg を追加。
- 2026-11-30: 実装手順3・4（設定生成・インストール・bootstrap）。Crucial P2 の NVMe 不具合をカーネル引数で回避。SSD 起動と WoL を確認。パターン talos-usb-halt-if-installed / crucial-p2-write-zeroes を追加。
- 2026-11-30: 実装手順5（Gateway API v1.6.3 の CRD + Cilium 1.20.5 を helm で）。ノード Ready、DNS・Service・外向きを確認。
- 2026-11-30: 実装手順6（Flux 2.10.1 を読み取り専用 Deploy Key で bootstrap、sops-age Secret、Cilium と Gateway API CRD を Flux の infrastructure に移管）。LB の IP は 192.168.210.240〜249 に決定。
- 2026-11-30: 実装手順7（local-path・cert-manager・LB プール/L2・Gateway・metrics-server）。Flux を controllers → configs の 2 段に分割。kubelet の serverTLSBootstrap を Talos パッチに追加。

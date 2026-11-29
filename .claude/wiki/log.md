# Wiki 作業ログ

- 2026-11-29: Wikiを作成

- 2026-11-29: リポジトリ作成。spec-interview で構成を決定し docs/design.md にまとめた（Cilium kube-proxyなし / Flux+SOPS(age) / local-path on UserVolume / Gateway API+cert-manager 自己署名CA / 固定IPは公開 / etcdバックアップはWindowsへ）。
- 2026-11-29: 実装手順1（ツール導入・age 鍵・.sops.yaml）。パターン sops-path-regex-windows を追加。
- 2026-11-30: 実装手順2（実機確認）。kexec で USB なしに Talos のメンテナンスモードを起動。遠隔操作の方針を design.md に追加。パターン kexec-remote-install / powershell-empty-arg を追加。

# talos-homelab

Talos Linux（ミニPC BOSGAME E2 1台）で Kubernetes を動かすホームラボ。**公開リポジトリ**。

- 秘密情報（secrets.yaml, controlplane.yaml, worker.yaml, talosconfig, kubeconfig, トークン類）は絶対にコミットしない。必要なら SOPS で暗号化して `*.sops.yaml` にする。
- コミット前に gitleaks で確認する。フックで止まったら --no-verify で回避せず原因を報告する。
- Talos は SSH もシェルも無い。ノード操作はすべて talosctl、設定は machine config のパッチ（talos/patches/）で行う。
- talosctl・Talos・Kubernetes の設定項目は記憶で書かず、context7 か公式ドキュメントで版を確かめる。

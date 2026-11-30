# talos-homelab

Talos Linux（ミニPC BOSGAME E2 1台）で Kubernetes を動かすホームラボ。**公開リポジトリ**。

- 秘密情報（secrets.yaml, controlplane.yaml, worker.yaml, talosconfig, kubeconfig, トークン類）は絶対にコミットしない。必要なら SOPS で暗号化して `*.sops.yaml` にする。
- 秘密の検査は `scripts/check-secrets.sh`（コミット前・push 前のフック、Actions、GitHub の push 保護）。止まったら --no-verify で回避せず原因を報告する。SaaS のトークンは必ず SOPS。ラボ内の IP は公開してよい。
- クラスタの状態は、まず `scripts/cluster-status.ps1` の要約を1回見る（cluster-status スキル）。人向けの画面は Headlamp と Grafana。
- Talos は SSH もシェルも無い。ノード操作はすべて talosctl、設定は machine config のパッチ（talos/patches/）で行う。
- talosctl・Talos・Kubernetes の設定項目は記憶で書かず、context7 か公式ドキュメントで版を確かめる。

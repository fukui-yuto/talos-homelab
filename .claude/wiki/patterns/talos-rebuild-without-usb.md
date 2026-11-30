# USB なしで Talos のクラスタを作り直す（reset で消す範囲と、変わる IP）

- 種別: 手順 / 失敗の回避
- 問題: 作り直し訓練で素の `talosctl reset` を使うと、ブート領域まで消えて USB を挿さないと起動しない。消したあとはノードが固定 IP（.13）に現れず、10分ほど見失った。Cilium を入れた直後は `kubectl exec` が `tls: internal error` で失敗した。
- 原因:
  - `talosctl reset` の既定は `--wipe-mode all` で、システムディスク全体を消す。
  - STATE には machine config（固定 IP の設定も）が入っているので、消すとメンテナンスモードの DHCP のアドレスで起動する。ARP の表は古い値が残っていて当てにならない。
  - `serverTLSBootstrap` を使っていると、kubelet の serving 証明書の CSR は承認する仕組み（Flux が入れる）が来るまで Pending のまま。
- 対処:
  - `--system-labels-to-wipe` に STATE・EPHEMERAL・u-<ユーザーボリューム名> を指定して消す。インストール済みの Talos が残り、メンテナンスモードで起動する。
  - LAN でポート 50000 が開いている IP を探し、そこへ `apply-config --insecure`。適用すると固定 IP に戻る。
  - CSR は Flux が入るまで `kubectl certificate approve` で手で承認する。
  - Flux は PAT を使わず、自前の SSH 鍵を Deploy Key にし、リポジトリの gotk-components / gotk-sync を適用する（runbook 5.1）。
- 根拠: raw/2026-11-30-monitoring-sample.md（作り直し訓練の記録）、docs/runbook.md 5章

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
- データ込みの作り直し（2026-12-01 の訓練、reset から全段 Ready まで約18分半）:
  - IP を探すとき、DHCP が .13 をそのまま返すことがある。探索から .13 を除かない（証明書が unknown authority ならメンテナンスモード）。
  - CNPG の Cluster は、Git に `bootstrap.recovery`（S3 から）を書いておくと、Flux が適用するだけで戻る。戻した Cluster は WAL の書き込み先 serverName を世代ごとに変える（元と同じだとアーカイブが衝突）。作り直すたびに recovery 元の世代と書き込み先の世代を1つ進める。S3 に何も無い最初の1回だけ initdb にする。
  - Velero の PVC は Flux が空の PVC を作るので、`flux suspend ks apps` → namespace 削除 → Restore → resume の順で戻す。restore helper の initContainer は既定で requests が付くので、requests 必須の VAP に拒否されなかった。
- 根拠: raw/2026-11-30-monitoring-sample.md（作り直し訓練の記録）、raw/2026-12-01-rebuild.md（データ込みの訓練）、docs/runbook.md 5章

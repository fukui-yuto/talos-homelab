# 2026-11-30 Talos のインストールと NVMe の不具合

- 1回目: kexec でメンテナンスモード→apply-config でインストール。bootstrap は 0 で返ったが、etcd/kubelet が Preparing のまま。dmesg に WRITE_ZEROES のタイムアウトが約40件、/var の XFS メタデータ破損。
- upgrade で直そうとしたが `meta.db: input/output error`。`talosctl reset --system-labels-to-wipe EPHEMERAL` のあと、ノードが見えなくなった（ping も WoL も無反応、画面も No signal）。
- 回復: USB を対策入り ISO（カーネル引数 nvme_core.io_timeout=300 / default_ps_max_latency_us=0）で書き直して起動。DHCP が来ず、ダッシュボードの F3 で固定 IP を手入力。
- USB 起動は「インストール済みなので停止」（talos.halt_if_installed=1）で止まり、50000 番が閉じたまま。SSD からの起動も失敗して BIOS に戻った（このとき SSD にはパーティションが残っていなかった）。
- もう一度 USB から起動したら未インストール扱いでメンテナンスモードに入り（DHCP 192.168.210.109）、apply-config→インストール完了（約3分）→ボリューム作成→bootstrap→etcd Running。NVMe/XFS エラー 0。
- USB を抜いて再起動→SSD から起動。電源オフ→WoL で起動も成功。

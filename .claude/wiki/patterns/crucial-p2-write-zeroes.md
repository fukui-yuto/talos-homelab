# Crucial P2（Phison）で WRITE_ZEROES がタイムアウトし XFS が壊れる

- 種別: 失敗
- 問題: Talos のインストール後、etcd/kubelet が Preparing のまま。dmesg に nvme の WRITE_ZEROES タイムアウト、XFS のメタデータ破損。
- 原因: CT1000P2SSD8（Phison 系、FW P2CR048）が WRITE_ZEROES や深い省電力状態で応答を返さない。
- 対処: schematic の extraKernelArgs に `nvme_core.io_timeout=300` と `nvme_core.default_ps_max_latency_us=0` を入れて入れ直す（カーネル引数は起動イメージに焼かれるので、machine config ではなく schematic で）。確認は `talosctl read /proc/cmdline` と `talosctl dmesg | Select-String 'nvme\d.*(timeout|abort|reset)|XFS.*(error|corrupt)'`。
- 根拠: raw/2026-11-30-install-nvme.md（対策後、作成・bootstrap・再起動でエラー 0）

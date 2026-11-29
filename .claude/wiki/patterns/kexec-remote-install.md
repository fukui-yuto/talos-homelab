# 既存の Linux から kexec で Talos を起動する（USB なしの入れ替え）

- 種別: 手順 / 成功
- 問題: 物理の USB 差し替えや BIOS 操作をせずに、離れた PC から Talos へ入れ替えたい。
- 原因: Talos のインストールには、メンテナンスモードの起動（ISO/PXE）が要る。
- 対処: 既存の Linux（Proxmox など）で `kexec-tools` を入れ、Image Factory の `kernel-amd64`・`initramfs-amd64.xz`・`cmdline-metal-amd64` を `curl -fsSL`（リダイレクトがある）で取得する。`kexec -l kernel-amd64 --initrd=initramfs-amd64.xz --command-line="$(cat cmdline-metal-amd64)"` のあと `systemctl kexec` を実行する。その前に Secure Boot が無効で lockdown が none なことを確かめる。起動後は MAC から IP を探し、50000 番ポートの応答を待つ。失敗しても、電源の入れ直しで元の OS に戻る（ディスクはまだ触っていない）。
- 根拠: raw/2026-11-30-kexec-install.md

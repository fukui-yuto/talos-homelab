# 機材メモ

2026-11-30 に、入れ替え前の Proxmox（pve-node03）上から調べた値。Talos を起動したら `talosctl get disks/links --insecure` で確かめ直す。

- 本体: BOSGAME E2
- CPU: AMD Ryzen 5 3550H（Zen+、4C/8T、Radeon Vega 8 内蔵）
- メモリ: 32GB（OS から見えるのは約 28GB。残りは内蔵 GPU に割り当て）
- ストレージ: NVMe 1台のみ
  - 型番: Crucial P2 1TB（`CT1000P2SSD8`、931.5GiB）
  - by-id: `nvme-CT1000P2SSD8_2221E6334009`
  - Linux 上の名前: `/dev/nvme0n1`（インストール先）
- NIC:
  - 有線: Realtek RTL8111/8168（PCI 02:00.0、rev 15、ドライバー `r8169`）、MAC `84:47:09:4d:5f:2d`
  - 無線: Realtek RTL8822CE（使わない）
- BIOS / UEFI:
  - UEFI 起動。Secure Boot は無効（Setup Mode）
  - 入れ替え前の起動順: Linux Boot Manager（systemd-boot）→ USB など
- Talos 1.14.6（メンテナンスモード）から見た値（2026-11-30 確認）:
  - ディスク: `nvme0n1`、1.0TB、モデル `CT1000P2SSD8`、シリアル `2221E6334009`
  - リンク: 有線は **`eno1`**（MAC `84:47:09:4d:5f:2d`、up）。無線はドライバーが無く出てこない（使わないので問題なし）
  - DHCP で `192.168.210.13/24` を取得（IPv6 の SLAAC アドレスも付く）
- ネットワーク（家の LAN）:
  - `192.168.210.0/24`、ゲートウェイ・DNS は `192.168.210.254`
  - 入れ替え前の IP: `192.168.210.13`（Proxmox で固定）

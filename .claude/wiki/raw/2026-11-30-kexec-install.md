# 2026-11-30 実装手順2: 実機確認（USB → kexec に切り替え）

- USB: Rufus は管理者として動くため、windows-mcp（非管理者）からは見えずクリックできなかった。代わりに、PowerShell スクリプトを `Start-Process -Verb RunAs` で起動し（UAC はユーザーが1回押す）、Disk 番号・型番・容量の安全確認 → Clear-Disk → `\\.\PhysicalDriveN` へ書き込み → 読み戻して SHA256 照合、で書けた。
- E2 には Proxmox（pve-node03、3ノードクラスタの1台。qnetd は Raspberry Pi 5）が入っていた。ユーザーの初回回答は「単体」だったが、後で訂正があった。**「単体か」は自分で確かめる（pvecm status）**。
- Proxmox の `/root/.ssh/authorized_keys` は `/etc/pve/priv/authorized_keys`（クラスタ共有）へのリンク。1台だけに鍵を足すときは `authorized_keys2`（ローカル）に書く。
- 失敗: PowerShell 7 から `ssh-keygen -N '""'` を実行すると、パスフレーズが空ではなく文字列 `""` になった。ssh -v では「Server accepts key」の直後に失敗する。`ssh-keygen -p -P '""' -N ''` で外して直った。空のパスフレーズは Bash から `-N ''` で渡す。
- kexec: Proxmox に `kexec-tools` を入れ、Image Factory の `kernel-amd64`・`initramfs-amd64.xz`・`cmdline-metal-amd64` を取得（`curl -L` が必要。302 リダイレクト）。`kexec -l ... --command-line="$(cat cmdline)"` → `systemctl kexec` で、USB も BIOS も触らずに Talos のメンテナンスモードが起動した。約1分で `192.168.210.13:50000` が応答した。
- 新しい IP の探し方: ping で全体を走査し、Get-NetNeighbor で MAC から IP を引き、50000 番ポートを確かめるスクリプトで見つけた。
- Talos での名前: ディスク `nvme0n1`、有線リンク `eno1`。Realtek NIC 用に schematic へ `siderolabs/realtek-firmware` を追加した（ID が変わる）。

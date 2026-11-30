# USB の Talos が「インストール済み」で止まり API が開かない

- 種別: 失敗
- 問題: ISO から起動した Talos が STAGE Booting のまま、50000/50001 番が connection refused。
- 原因: ISO には `talos.halt_if_installed=1` が付いていて、SSD に Talos があると止まる。ダッシュボードのログに "already installed to disk but booted from another media" と出る。
- 対処: 入れ直したいなら SSD 側を消す（SSD から起動して `talosctl reset`、または起動オプションに `talos.experimental.wipe=system`）。普段の起動なら USB を抜く。インストール直後も USB を抜いてから再起動する。
- 根拠: raw/2026-11-30-install-nvme.md

# hostUsers: false の Pod が「no space left on device」で作れない（Talos）

- 種別: 失敗 / Talos 特有
- 問題: `hostUsers: false` の Pod が ContainerCreating のまま止まる。Event に「failed to create network namespace for sandbox: failed to start noop process for unshare: fork/exec /proc/self/exe: no space left on device」。ディスクは空いている。
- 原因: Talos は既定で sysctl `user.max_user_namespaces=0` に固めている。ユーザー名前空間を作れる数が 0 なので、容量ではなくこの上限が「no space」として出る。Kubernetes 1.36 では機能自体は GA で、kubelet 側の設定は要らない。
- 対処: `talos/patches/user-namespaces.yaml`（`kind: SysctlConfig` の `params: user.max_user_namespaces: "11255"`）を足し、`scripts/gen-config.ps1` のパッチ一覧に入れて、gen-config → `apply-config --dry-run` → `apply-config`。**再起動なし**。確認は `talosctl read /proc/sys/user/max_user_namespaces`。反映後、止まっていた Pod は自動で起動した。
- 確かめ方: Pod 内で `cat /proc/self/uid_map`。`0 <高い番号> 65536` ならホストと分離されている（既定は `0 0 4294967295`）。
- 注意: ユーザー名前空間はカーネルの権限昇格の入口になりやすいので、使う Pod だけ `hostUsers: false` にする（Pod 側を守る使い方）。
- 根拠: raw/2026-12-01-lab.md

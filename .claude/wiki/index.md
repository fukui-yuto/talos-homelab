# プロジェクトWiki 目次

WikiSkillループ: raw/（生ログ）→ patterns/（パターン）→ ../skills/（スキル）。詳しくはグローバルの `project-wiki` スキルを参照。

| パターン | 種別 | 問題 | 原因 | 対処 |
|---|---|---|---|---|
| [sops-path-regex-windows](patterns/sops-path-regex-windows.md) | 失敗 | sops が "no matching creation rules" | Windows のパスは `\` 区切り | path_regex を `[/\\]` で両対応 |
| [kexec-remote-install](patterns/kexec-remote-install.md) | 手順 | USB なしで Talos に入れ替えたい | メンテナンスモードの起動が要る | 既存 Linux から Image Factory の kernel/initramfs を kexec |
| [powershell-empty-arg](patterns/powershell-empty-arg.md) | 失敗 | ssh 鍵が使えない | PowerShell 7 で `'""'` が文字列 `""` になる | 空の引数は `''`。作った鍵を `-y -P ''` で確かめる |
| [talos-usb-halt-if-installed](patterns/talos-usb-halt-if-installed.md) | 失敗 | USB の Talos が Booting のまま API が開かない | ISO の halt_if_installed が SSD の Talos を見て停止 | SSD を消すか USB を抜く |
| [crucial-p2-write-zeroes](patterns/crucial-p2-write-zeroes.md) | 失敗 | etcd が Preparing のまま・XFS 破損 | Crucial P2 の WRITE_ZEROES タイムアウト | schematic にカーネル引数を足して入れ直す |
| [windows-curl-schannel-revoke](patterns/windows-curl-schannel-revoke.md) | 失敗 | curl.exe が revocation status is unknown | schannel が自己署名 CA の失効確認をする | `--ssl-no-revoke` を付ける |
| [gh-active-account-404](patterns/gh-active-account-404.md) | 失敗 | gh api の設定変更が 404 | アクティブアカウントが所有者でない | その1回だけ `GH_TOKEN=$(gh auth token -u 所有者)` |
| [talos-rebuild-without-usb](patterns/talos-rebuild-without-usb.md) | 手順 | 作り直しで起動しない・ノードを見失う | 素の reset はブート領域まで消す、STATE を消すと DHCP の IP になる | ラベルを指定して消し、ポート 50000 で探す |
| [flux-remote-resource-hang](patterns/flux-remote-resource-hang.md) | 失敗 | Flux の段が Reconciliation in progress のまま全部止まる | kustomization が GitHub の外部マニフェストを毎回取りに行き、取得が固まる | controller を再起動し、外部マニフェストは vendor/ に取り込む |
| [helmrelease-valuesfrom-watch](patterns/helmrelease-valuesfrom-watch.md) | 失敗 | values の ConfigMap を変えても Helm が upgrade しない | helm-controller は参照先の変更を監視しない（interval 待ち） | ConfigMap に `reconcile.fluxcd.io/watch: Enabled` |
| [headlamp-plugin-pinned](patterns/headlamp-plugin-pinned.md) | 手順 | Headlamp のプラグインを固定した版で入れたい | 公式イメージは遅れ、プラグインマネージャーは latest | init コンテナで tarball を SHA256 照合して展開 |

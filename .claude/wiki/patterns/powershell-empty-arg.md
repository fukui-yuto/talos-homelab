# PowerShell 7 から外部コマンドに空文字列を渡すと `""` になる

- 種別: 失敗 / 環境
- 問題: `ssh-keygen -N '""'` で作った鍵が使えない（ssh -v で「Server accepts key」の直後に失敗し、BatchMode では理由が出ない）。
- 原因: PowerShell 7.3 以降はネイティブ引数をそのまま渡すので、`'""'` は空ではなく2文字の `""` になる。それがパスフレーズになった。
- 対処: 空の引数は Bash から `-N ''` で渡すか、PowerShell なら `-N ''` と書く。作った鍵は `ssh-keygen -y -P '' -f 鍵` で、パスフレーズ無しで読めるかを確かめる。
- 根拠: raw/2026-11-30-kexec-install.md

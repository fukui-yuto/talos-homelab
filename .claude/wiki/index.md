# プロジェクトWiki 目次

WikiSkillループ: raw/（生ログ）→ patterns/（パターン）→ ../skills/（スキル）。詳しくはグローバルの `project-wiki` スキルを参照。

| パターン | 種別 | 問題 | 原因 | 対処 |
|---|---|---|---|---|
| [sops-path-regex-windows](patterns/sops-path-regex-windows.md) | 失敗 | sops が "no matching creation rules" | Windows のパスは `\` 区切り | path_regex を `[/\\]` で両対応 |
| [kexec-remote-install](patterns/kexec-remote-install.md) | 手順 | USB なしで Talos に入れ替えたい | メンテナンスモードの起動が要る | 既存 Linux から Image Factory の kernel/initramfs を kexec |
| [powershell-empty-arg](patterns/powershell-empty-arg.md) | 失敗 | ssh 鍵が使えない | PowerShell 7 で `'""'` が文字列 `""` になる | 空の引数は `''`。作った鍵を `-y -P ''` で確かめる |

# プロジェクトWiki 目次

WikiSkillループ: raw/（生ログ）→ patterns/（パターン）→ ../skills/（スキル）。詳しくはグローバルの `project-wiki` スキルを参照。

| パターン | 種別 | 問題 | 原因 | 対処 |
|---|---|---|---|---|
| [sops-path-regex-windows](patterns/sops-path-regex-windows.md) | 失敗 | sops が "no matching creation rules" | Windows のパスは `\` 区切り | path_regex を `[/\\]` で両対応 |

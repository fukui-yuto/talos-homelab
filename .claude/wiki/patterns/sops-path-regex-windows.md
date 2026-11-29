# SOPS の path_regex が Windows で一致しない

- 種別: 失敗 / 環境
- 問題: `sops -e` が "no matching creation rules found" で止まる。
- 原因: Windows では sops が照合するパスが `\` 区切りになる。`^talos/.*` のように `/` だけを書くと一致しない。
- 対処: `(^|[/\\])talos[/\\].*\.sops\.yaml$` のように両方の区切りに合わせる。ルールを変えたら、ダミーのファイルで暗号化→復号の往復を試してから消す。正規表現の入った YAML は sed ではなく Write で丸ごと書く。
- 根拠: raw/2026-11-29-tooling.md

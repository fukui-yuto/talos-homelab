# Renovate が素のマニフェストの image: 行を更新していなかった

- 種別: 失敗
- 問題: Deployment などに直接書いた `image:`（例: Ollama のダイジェスト）に、Renovate が更新の PR を一度も出していなかった。
- 原因: Renovate の kubernetes manager は `managerFilePatterns` の既定が空で、設定しない限り何も読まない。`config:recommended` には docker のダイジェスト固定（pinDigests）も入っていない。
- 対処:
  - `renovate.json` で kubernetes manager の `managerFilePatterns` に `kubernetes/**.yaml` を入れる（生成物の `gotk-components.yaml` は `ignorePaths`）。
  - docker の datasource に `pinDigests: true`。
  - HelmRelease の values の `tag:` や CNPG の `imageName` は manager が拾わないので、custom regex と `# renovate: depName=<image>` のコメントで追う。
  - 入れたあとは手動実行（logLevel=debug）で、対象の依存が一覧に出るかを確かめる。
- 根拠: raw/2026-12-01-hardening2.md。docs.renovatebot.com の kubernetes manager の説明。

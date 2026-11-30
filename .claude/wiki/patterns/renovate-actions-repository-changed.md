# Actions で動かす Renovate が repository-changed で中断し、PR も Issue も作らない

- 種別: 失敗 / 構成
- 問題: `.github/workflows/renovate.yml`（renovatebot/github-action、トークンは `GITHUB_TOKEN`）を何度実行しても、ログの最後が `Repository has changed during renovation - aborting`（`"result": "repository-changed"`）で終わり、Dependency Dashboard の Issue も PR もできなかった。workflow 自体は成功（緑）になるので気づきにくい。
- 最初の見立て（外れ）: 実行中に別の担当が main に push したから。push を止めて実行しても同じだった。
- 原因: 手動実行で `LOG_LEVEL=debug` にすると、直前に `Caught error setting branch status - aborting` と `Error: integration-unauthorized` が出ていた。Renovate は更新ブランチに commit status（「最低公開日数を待っている」など）を付けるが、workflow の permissions に `statuses: write` が無く拒否されていた。Renovate はこのエラーを `repository-changed` として上に渡すため、名前からは原因が分からない。
- 対処:
  - permissions に `statuses: write` を足した（contents・pull-requests・issues の write に加えて）。次の実行で Dashboard（Issue #3）と PR 2件ができた。
  - workflow_dispatch に `logLevel`（info / debug）の入力を足し、次に止まったときすぐ debug のログを見られるようにした。action は `LOG_LEVEL` をコンテナに渡す。
  - 消した正規表現の manager が作った古いブランチ（`renovate/kubernetes-sigs-gateway-api-1.x`）と `refs/renovate/branches/...` も消した（原因ではなかったが、残っていると古い内容の PR の元になる）。
- ついでに分かったこと: `GITHUB_TOKEN` で作った PR では他の workflow（validate）が走らない。マージ前はブランチを手元に取って `scripts/validate-manifests.sh` を回す。
- 根拠: raw/2026-12-01-finish.md

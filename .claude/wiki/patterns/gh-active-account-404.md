# gh api がリポジトリ設定の変更で 404 になる

- 種別: 失敗 / 環境
- 問題: `gh api -X PATCH repos/<owner>/<repo>` が Not Found (404)。読み取りは通る。
- 原因: gh に複数アカウントでログインしていて、アクティブが所有者でない（`gh api repos/<owner>/<repo> --jq .permissions` で admin=false）。権限が無いと GitHub は 403 でなく 404 を返す。
- 対処: `gh auth status` で確認し、その1回だけ `GH_TOKEN=$(gh auth token -u <所有者>) gh api ...` で実行する。アクティブアカウントは切り替えない（他の作業に影響する）。
- 根拠: raw/2026-11-30-secret-guard.md

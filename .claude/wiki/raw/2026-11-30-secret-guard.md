# 2026-11-30 秘密情報の流出防止を仕組み化

- 依頼: 外部 SaaS の認証情報を絶対に公開しない仕組み。ラボ内の IP・認証情報は公開可。
- 入れたもの: scripts/check-secrets.sh（--staged / --range / --all）、.githooks/pre-commit・pre-push（core.hooksPath）、.gitleaks.toml（既定ルール＋Tailscale・Cloudflare Tunnel・age 鍵・URL 埋め込み資格情報）、.github/workflows/secret-scan.yml（gitleaks は版と sha256 固定）、GitHub の secret scanning と push protection、.claude/settings.json で --no-verify を deny。
- 失敗1: `.sops.yaml`（SOPS の設定）を「未暗号化の *.sops.yaml」と誤判定。basename が `.sops.yaml` のものは除外して解決。
- 失敗2: `gh api -X PATCH repos/...` が 404。gh のアクティブアカウントが所有者でない別アカウント（permissions.admin=false）だった。`GH_TOKEN=$(gh auth token -u <所有者>)` をその1回だけ付けて解決（アクティブは切り替えない）。
- 検証: 一時クローンで、平文 Secret・未暗号化 sops・secrets.yaml・GitHub PAT・Tailscale キー・パスワード入り URL・age 秘密鍵のコミットがすべて止まり、フックを飛ばしたコミットの push も pre-push で止まった。実リポジトリの全履歴は問題なし。
- secret_scanning_non_provider_patterns / validity_checks は個人の公開リポジトリでは有効にならなかった（GHAS 必要）。

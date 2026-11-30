# クローンしたら最初に1回実行する: 秘密情報の検査フック（.githooks/）を有効にする
# 使い方: pwsh scripts/setup-hooks.ps1
$ErrorActionPreference = 'Stop'
Set-Location (git rev-parse --show-toplevel)
git config core.hooksPath .githooks
if (-not (Get-Command gitleaks -ErrorAction SilentlyContinue)) {
    Write-Warning 'gitleaks が無いため、フックがコミットを止めます。winget install Gitleaks.Gitleaks で入れてください。'
}
Write-Host "core.hooksPath = $(git config core.hooksPath)（pre-commit / pre-push が有効）"

#!/usr/bin/env bash
# 秘密情報が公開リポジトリに入るのを止める検査。
# コミット前フック・push 前フック・GitHub Actions から呼ぶ。手で実行してもよい。
#
#   scripts/check-secrets.sh --staged          # ステージ済みの変更（pre-commit）
#   scripts/check-secrets.sh --range A..B      # push する範囲（pre-push）
#   scripts/check-secrets.sh --all             # 今のツリー全体と全履歴（CI）
#
# 止めるもの:
#   1. 秘密のファイル名（secrets.yaml, talosconfig, kubeconfig, 鍵, .env など）
#   2. 暗号化されていない *.sops.yaml
#   3. *.sops.yaml 以外の Kubernetes Secret、Talos の生成設定・kubeconfig の中身、秘密鍵
#   4. gitleaks（SaaS のトークン・API キー・パスワード入り URL など。設定は .gitleaks.toml）
# 誤検知の逃げ道: gitleaks はその行に `# gitleaks:allow`。1〜3 は仕組みの側を直す。
set -uo pipefail

mode="${1:---staged}"
range="${2:-}"
cd "$(git rev-parse --show-toplevel)" || exit 2

fail=0
report() { printf '  \033[31m✗\033[0m %s: %s\n' "$1" "$2" >&2; fail=1; }

case "$mode" in
  --staged)
    ref=":"
    mapfile -d '' files < <(git diff --cached --name-only --diff-filter=ACMR -z) ;;
  --range)
    [ -n "$range" ] || { echo "使い方: $0 --range A..B" >&2; exit 2; }
    tip="${range##*..}"; tip="${tip%% *}"
    ref="${tip}:"
    # 範囲内のどのコミットで足されたファイルも名前で検査する（後で消していても履歴に残るため）
    mapfile -t files < <(git log --name-only --diff-filter=ACMR --format= $range | sort -u) ;;
  --all)
    ref="HEAD:"
    mapfile -d '' files < <(git ls-files -z) ;;
  *) echo "不明なモード: $mode" >&2; exit 2 ;;
esac

content() { git show "${ref}$1" 2>/dev/null; }

# ---- 1〜3: ファイル名と中身 ----
for f in "${files[@]}"; do
  [ -n "$f" ] || continue
  base="${f##*/}"

  case "$base" in
    .sops.yaml) continue ;;   # SOPS の設定ファイル（公開鍵だけ）
    *.sops.yaml|*.sops.yml|*.sops.json) ;;
    secrets.yaml|secrets.yml|talosconfig|kubeconfig|controlplane.yaml|worker.yaml|\
    keys.txt|*.key|*.pem|*.p12|*.pfx|*.jks|id_rsa|id_ecdsa|id_ed25519|\
    .env|.env.*|*.tfstate|*.tfstate.*|credentials|credentials.json|.netrc|.npmrc|.pypirc)
      report "$f" "秘密のファイル名。コミットしない（必要なら SOPS で *.sops.yaml にする）"
      continue ;;
  esac

  body="$(content "$f")" || continue
  # バイナリは飛ばす
  if printf '%s' "$body" | grep -qI . ; then :; else continue; fi

  case "$base" in
    *.sops.yaml|*.sops.yml|*.sops.json)
      if ! printf '%s' "$body" | grep -qE '^"?sops"?:' || ! printf '%s' "$body" | grep -qE 'mac"?: *"?ENC\['; then
        report "$f" "*.sops.yaml なのに暗号化されていない（sops -e -i で暗号化する）"
      fi
      continue ;;
  esac

  if printf '%s' "$body" | grep -qE '^kind:[[:space:]]*Secret[[:space:]]*$'; then
    report "$f" "Kubernetes の Secret が平文。*.sops.yaml にして SOPS で暗号化する"
  fi
  if printf '%s' "$body" | grep -qE '(secretboxEncryptionSecret|aescbcEncryptionSecret|bootstraptoken|client-key-data):'; then
    report "$f" "Talos の生成設定か kubeconfig の中身に見える（talosctl gen の出力はコミットしない）"
  fi
  if printf '%s' "$body" | grep -qE '^[[:space:]]+key:[[:space:]]+[A-Za-z0-9+/=]{100,}[[:space:]]*$'; then
    report "$f" "base64 の秘密鍵（talosconfig など）に見える"
  fi
  if printf '%s' "$body" | grep -qE -- '-----BEGIN ([A-Z]+ )?PRIVATE KEY-----'; then
    report "$f" "秘密鍵が含まれている"
  fi
done

# ---- 4: gitleaks ----
if ! command -v gitleaks >/dev/null 2>&1; then
  echo "gitleaks が見つからない。入れてから再実行する（Windows: winget install Gitleaks.Gitleaks）" >&2
  exit 1
fi
gl=(gitleaks git --no-banner --redact --config .gitleaks.toml --log-level warn)
case "$mode" in
  --staged) "${gl[@]}" --pre-commit --staged . || fail=1 ;;
  --range)  "${gl[@]}" --log-opts="$range" . || fail=1 ;;
  --all)    "${gl[@]}" . || fail=1
            gitleaks dir --no-banner --redact --config .gitleaks.toml --log-level warn . || fail=1 ;;
esac

if [ "$fail" -ne 0 ]; then
  cat >&2 <<'EOF'

秘密情報の検査で止めました。
- SaaS のトークン・パスワードなら: リポジトリから外し、SOPS で暗号化した *.sops.yaml に入れる。
  すでにどこかへ push していたら、そのトークンは失効させて作り直す（履歴から消すだけでは不十分）。
- 誤検知なら: gitleaks はその行の末尾に `# gitleaks:allow`。
- --no-verify で回避しない。GitHub Actions と GitHub の push 保護でも同じものを止める。
EOF
  exit 1
fi
echo "秘密情報の検査: 問題なし ($mode)"

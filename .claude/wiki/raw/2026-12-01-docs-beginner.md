# 2026-12-01 初心者向けの文書の整備

## 背景
「外部に見せたとき、初心者でも分かる情報になっているか」と聞かれて点検した。読み手は Kubernetes の初心者と、採用担当・技術者の両方。

## 点検で見つかった不足
- 前提の説明（Talos・GitOps とは何か）が無く、README がいきなり成果の一覧から始まる。
- 用語（VAP/MAP・LB-IPAM・WAL・Kopia・OBI・SOPS など）の説明が無い。
- 読む順番が無い（文書一覧は architecture → roadmap → design の順で、初心者には逆順）。
- フォークした人が替える値（IP、age 鍵、Deploy Key、Git の URL、schematic）がまとまっていない。
- Tailscale・Discord を消したことによるリンク切れ（別のセッションのコミット b0f9306 で解消済みだった）。

## やったこと
- `docs/getting-started.md`: 読む順番、用意するもの、自分の環境で替える値（ファイルの場所つき）、始め方。
- `docs/glossary.md`: 分野ごとの用語集。
- README: 冒頭に「初めての人へ」、文書一覧の先頭に上の2つ、ディレクトリ欄を更新。

## 確かめたこと
- README・getting-started・glossary・runbook・architecture のリンク先とアンカーを、GitHub の見出しの規則に近い変換で照合し、切れは 0件。
- `scripts/check-secrets.sh` は問題なし。

## 学び
- 環境に固有の値の場所は `git grep 192.168.210` で全部出る。替える値の一覧はこれで作り、文書にもこの探し方を書いた。

# 2026-12-01 Renovate PR #1（Gateway API v1.7.0）の取り込み

- 残りの確認: ロードマップで未完は M6-1（Tailscale、ユーザーの OAuth クライアント待ち）と継続作業だけ。手を付けられるのは Renovate PR #1 だった。
- 確かめたこと:
  - クラスタの CRD の storedVersions（v1、referencegrants は v1beta1）は、v1.7.0 の standard-install.yaml でもすべて served のまま残る。
  - Cilium 1.20.5 の go.mod は `sigs.k8s.io/gateway-api v1.6.3`。v1.7.0 の Breaking Changes は experimental チャネルだけで、standard は retry などの追加と検証の強化。
  - → 上げても Cilium は新しい項目を無視するだけと判断。戻すときも保存済みの版が同じなので revert で戻せる。
- 結果: マージ後、Flux 44件が dd6b7c9 で同期、CRD の bundle-version は v1.7.0、Gateway は Programmed、HTTPRoute 5本すべて Accepted、cilium-operator にエラー無し。IP 直指定で Grafana 302・sample 200。
- 失敗1: この PC に `kustomize` が無く、`scripts/vendor-remote.sh` が1つ目で止まって local-path のファイルがヘッダーだけで上書きされた（git checkout で戻した）。→ スクリプトを、kustomize が無ければ `kubectl kustomize` を使い、一時ファイルに書いてから置き換える形に直した。存在しない版で失敗させ、既存のファイルが残ることを確かめた。
- 失敗2: `gh pr merge` が権限エラー（アクティブアカウントが所有者でない）。パターン gh-active-account-404 のとおり `GH_TOKEN=$(gh auth token -u 所有者)` で通った。
- 気づき: この PC は DNS が LAN 向け DNS（192.168.210.241）を向いておらず hosts の行も無いので、`*.home.arpa` が引けない。LAN 向け DNS 自体は正しく答える。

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

## 続き: 本番チャートの OCI への移行（ユーザーの選択）

- cert-manager（`oci://quay.io/jetstack/charts/cert-manager` v1.21.3）と kube-prometheus-stack（`oci://ghcr.io/prometheus-community/charts/kube-prometheus-stack` 93.9.0）を、HelmRepository から OCIRepository（ref.tag）＋ chartRef に替えた。版は据え置き。事前に `helm show chart oci://...` でタグの実在とダイジェストを確かめた。
- `kubectl apply --dry-run=server`（クライアント側の apply）だと「either chart or chartRef must be set」で拒否される。既存の `chart` が残ったまま `chartRef` が足されるため。Flux と同じ `--server-side --field-manager=kustomize-controller` で dry-run すると `chart` が消えて通る。本番の反映も問題なし。
- 反映: どちらも「Helm upgrade succeeded ... .v2」で同じリリースのまま更新。古い HelmChart と HelmRepository は消えた。Grafana の /api/health は 200、証明書4枚 Ready。
- 失敗: upgrade の直後、Trivy の走査 Job の Pod（終わったコンテナが未 Ready）を `cluster-status.ps1` が異常と出した。ダッシュボードだけ直してあり、スクリプトは未対応だった → Job の Pod が Running で待ちが無ければ正常とみなすように直した。同じ形のテスト用 Job を作り、直す前は異常・直した後は正常になることを確かめた。

## 続き: 不要な項目の削除（ユーザーの判断）

- ユーザーの判断で、M6 Tailscale（OAuth クライアントが要る）、Discord への通知の切り替え（Webhook が要る）、HPA の 0 台（アダプターが要る）は「対応不要」として削除した。
- 消したもの: `kubernetes/optional/tailscale/`、`docs/tailscale.md`、`scripts/set-discord-webhook.ps1`、Discord 用の SOPS の Secret 2つ、Flux の Provider discord、Alertmanager の receiver discord、`kubernetes/apps/lab/hpa-zero/`。通知はクラスタ内の受け口（webhook-sink）だけになった。
- 残したもの: Wiki の生ログと引き継ぎメモ（当時の記録）、gitleaks の Tailscale の鍵の検査（流出防止）、design.md の M1 の対象外の一覧。

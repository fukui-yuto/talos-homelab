# ポリシーは VAP/MAP と Kyverno を使い分ける（Kyverno 1.20 は旧 ClusterPolicy を受け付けない）

- 種別: 設計 / セキュリティ
- 問題: 「latest タグ禁止」「requests 必須」「既定ラベル付与」「namespace を作ったら NetworkPolicy を生成」「イメージの署名検証」を、どの仕組みで書くか。
- 使い分け:
  - **VAP / MAP（K8s 標準、admissionregistration.k8s.io/v1、1.37 で GA）**: 1 つのリクエストの中身だけで決まる検証・変更。API サーバーの中で CEL が動くので、別の Pod が要らず、止まる心配もない。`latest` 禁止・requests 必須（VAP）、ラベル付与（MAP）はこちら。適用先は binding の `namespaceSelector` で絞る（ラベル `homelab.dev/policy: enforced`）。
  - **Kyverno**: 別のリソースを作る（generate）、外部（レジストリ・cosign の署名）を見る、レポート（PolicyReport）を残す。VAP では書けないものだけを書く。Kyverno が止まると webhook の `failurePolicy` 次第で作成が止まるので、任意のポリシーは `Ignore`。
- 落とし穴:
  - **Kyverno 1.20 は `kyverno.io/v1` ClusterPolicy の作成・更新を webhook で拒否する**（読み取りと削除だけ）。資料や古い例は ClusterPolicy で書いてあるので注意。新形式は `policies.kyverno.io/v1` の `GeneratingPolicy`（`generator.Apply`）、`ImageValidatingPolicy`（`verifyImageSignatures`）、`ValidatingPolicy`、`MutatingPolicy`。書き方は kyverno/policies リポジトリの `*-gpol` `*-ivpol` ディレクトリが最新の例。
  - GeneratingPolicy で「ラベル付きの namespace だけ」にするには `matchConstraints.objectSelector`（Namespace 自身のラベル）を使う。`namespaceSelector` は Namespace 自身には効かない。
  - VAP は段階を `validationActions: [Warn, Audit]` → `[Deny, Audit]` と上げる。Warn だと kubectl に理由が出るので、拒否する前に影響を試せる。`messageExpression` で違反したコンテナ名を出すと分かりやすい。
  - 同じ Flux の段に CRD と CR を置かない（Kyverno の CRD は `security`、ポリシーは `security-configs`）。
- 根拠: raw/2026-12-01-security.md

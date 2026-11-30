# Gateway API 1.6: ListenerSet は Gateway の許可が先に要る。実験で Gateway を変えたときの戻し方

- 種別: 手順 / 注意
- 問題: namespace 側から Gateway にリスナーを足す ListenerSet を作ったが、`Accepted=False`（NotAllowed）。また、実験のために Flux 管理の Gateway を kubectl で変えると、後で戻しにくい。
- 原因: Gateway の `spec.allowedListeners`（既定は何も許可しない）が無い。Flux（SSA）は Git に無いフィールドを消さないので、kubectl で足した allowedListeners は Flux を再開しても残る。
- 対処:
  - ListenerSet を使うなら Gateway に `allowedListeners.namespaces.from: All`（または Selector）。ListenerSet は `parentRef` で Gateway を指し、HTTPRoute は `parentRefs` の `kind: ListenerSet` + `sectionName` で付ける。
  - 実験の手順: `flux suspend ks infrastructure-configs` → `kubectl patch`（実験用の差分）→ 実験 → 実験物を削除 → `kubectl patch --type json -p '[{"op":"remove","path":"/spec/allowedListeners"}]'` → `flux resume`。
  - ワイルドカード証明書は 1 段しか覆わない（`*.home.arpa` は `a.b.home.arpa` に合わない）。ListenerSet 側のリスナーには、名前空間に自前の Certificate（ClusterIssuer homelab-ca）を作って certificateRefs で指す。
  - TCPRoute は、Gateway に `protocol: TCP` のリスナーと `allowedRoutes.kinds: TCPRoute` が要る。別の LB の IP が要るなら別の Gateway を作る（Cilium は Gateway ごとに LoadBalancer Service を作る）。
- 確かめた版: Gateway API v1.6.3（standard チャネルに listenersets・tcproutes）、Cilium 1.20.5。
- 根拠: raw/2026-12-01-lab.md

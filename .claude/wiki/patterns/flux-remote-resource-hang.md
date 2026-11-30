# Flux の kustomize build が GitHub の取得で止まり、全部の段が止まる

- 種別: 失敗 / 構成
- 問題: push の後、`infrastructure` が「Reconciliation in progress」（Building manifests）のまま15分以上進まず、依存している下流の段（configs・monitoring・apps）もすべて待ちになった。`flux reconcile` もタイムアウトした。
- 原因: kustomization.yaml で、外部のマニフェストを GitHub から直接読み込んでいた（`github.com/...?ref=` と `raw.githubusercontent.com/...`）。そのため kustomize-controller が build のたびに GitHub へ取りに行く。一時的に取得がタイムアウトしたあと、その reconcile が戻ってこなかった。クラスタから GitHub へは普通に通信できていたので、ネットワークの問題ではなく、取得の途中で固まったと考えられる。
- 対処:
  - その場では `kubectl -n flux-system rollout restart deploy/kustomize-controller` で戻った（約3分で全部 Ready）。
  - 根本の対処として、外部マニフェストを `scripts/vendor-remote.sh` で vendor/ に取り込み、kustomization からはファイルを参照するようにした。`kubectl kustomize` の出力が前と同じであることを diff で確かめた。
  - 版は vendor-remote.sh の `# renovate:` の行に置き、Renovate がそこを書き換える。CI がスクリプトを実行して `git diff --exit-code` するので、取り込み忘れは CI で落ちる。
- 根拠: raw/2026-12-01-m2.md

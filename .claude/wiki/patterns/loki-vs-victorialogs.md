# ログ基盤は Loki と VictoriaLogs のどちらにするか（実測の比較と結論: Loki を採用）

- 種別: 比較 / 判断
- 問題: M3-2。同じログを両方に送り、検索の速さ・メモリ・ディスク・書き味を比べて、片方を消す。
- 条件: 単一ノード（Ryzen 5 3550H / 32GB / NVMe）。Alloy が Pod のログ（Kubernetes API 経由）と Talos のログ（machined・kernel）を両方に送る。保持は 7日、PVC 20Gi。
  Loki: コミュニティ版チャート 21.2.3（Loki 3.7.10、Monolithic、tsdb v13、filesystem）。VictoriaLogs: チャート 0.13.13（v1.54.0）。測定時点でどちらも約 2 時間分、**同じ約 12.8 万行**を受けた（Loki 128122 行、VictoriaLogs 128121 行）。
- 測定結果（2026-12-01、1 時間の範囲、7 回の中央値。Loki は LogQL、VictoriaLogs は LogsQL）:

| 項目 | Loki | VictoriaLogs |
|---|---|---|
| メモリ（kubectl top、約 12.8 万行） | 162 MiB | 179 MiB |
| ディスク（PVC の実使用、talosctl du） | 17.98 MB（WAL 込み） | 6.77 MB |
| 検索: namespace で絞る（1000 行） | 81 ms | 38 ms |
| 検索: 1 namespace で全文 `level=warn` | 35 ms | 17 ms |
| 検索: 全 namespace から `error`（1000 行） | 239 ms | 51 ms |
| 検索: 正規表現 `timeout\|refused` | 192 ms | 90 ms |
| 検索: Talos kernel のログ | 64 ms | 30 ms |
| Grafana との接続 | 標準のデータソース（追加なし）。derivedFields でログ→トレースが書ける | プラグイン（victoriametrics-logs-datasource）が要る。Grafana の chart の値を触る必要があり、この分担では入れられなかった |
| Alloy からの送り方 | `loki.write` | `loki.write`（`/insert/loki/api/v1/push` の Loki 互換）で足りた |
| 設定の量 | チャートの既定が分散構成向けで、Monolithic でも 0 にする項目が多い（backend/read/write など、キャッシュ、ゲートウェイ、カナリア）。保持は compactor の設定が要る | 値は数行。保持は `retentionPeriod: 7d` と `retentionDiskSpaceUsage` で済む |
| クエリ言語 | LogQL（Prometheus に近い。メトリクスにもできる） | LogsQL（全文検索が素直。`"error"` だけで検索できる） |

- 結論: **Loki を採用**し、VictoriaLogs は Git から消した（Flux が prune）。
  - 速さ・ディスク・設定の簡単さは VictoriaLogs が勝つ。ただし、この規模（約 13 万行 / 2 時間）ではどちらも十分速く、差は数十〜200 ms で体感に出ない。
  - Loki を選んだ決め手は、Grafana にそのまま繋がること（プラグイン不要）、ログ→トレース（derivedFields）と Tempo の tracesToLogs が標準で書けること、LogQL を後の M3-4（ダッシュボード）や M4（違反の可視化）で使い回せること。
  - VictoriaLogs の弱点はこの環境では「Grafana のプラグインを足す手間」だけ。ログが増えてディスクや検索が苦しくなったら、Alloy の送り先を変えるだけで移れる（Alloy の `loki.write` に endpoint を足し、PVC を作る）。
- 気づき:
  - 測定の限界: 2 時間分・約 13 万行では差が小さい。高カーディナリティなログや数日分の量で比べたわけではない。Loki のディスクは WAL とまだ圧縮前のチャンクを含むので、時間がたつと縮む可能性がある。
  - VictoriaLogs は Loki 互換の push を受けるとき、空行のメッセージを `missing _msg field` というダミーで保存する。
  - ラベル（Loki）= フィールド（VictoriaLogs）。Alloy で付けるラベルは namespace・pod・container・app の 4 つに絞った（カーディナリティ対策）。
- 根拠: raw/2026-12-01-observability.md

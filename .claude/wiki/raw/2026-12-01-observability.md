# 2026-12-01 M3 観測（Loki・Alloy・VictoriaLogs の比較・Tempo・OBI）

## 使った版
- Loki: grafana-community/loki チャート 21.2.3（Loki 3.7.10）。`grafana/helm-charts` の loki チャート（7.x）は Enterprise Logs 向けの説明で、Tempo のチャートは `deprecated: true`。コミュニティ版に移っていた。
- Alloy: grafana/alloy チャート 1.16.0（Alloy v1.22.0）。Tempo: grafana-community/tempo チャート 3.2.1（Tempo 3.1.1）。VictoriaLogs: victoria-logs-single 0.13.13（v1.54.0、比較後に削除）。
- OBI: OpenTelemetry 公式 helm-charts の opentelemetry-ebpf-instrumentation 0.16.4（OBI v1.0.0、2026-10-30。旧 Grafana Beyla）。イメージは ghcr.io/open-telemetry/opentelemetry-ebpf-instrumentation/ebpf-instrument。

## 詰まったこと
- **Alloy が CrashLoopBackOff**: `loki.source.kubernetes` に `tail_from_end` は無い（v1.22.0）。設定の誤りは Pod のログの `unrecognized attribute name` で分かる。位置（時刻）を保存して SinceTime で続きを読むので、再起動しても重複しにくい。
- **VictoriaLogs の PVC が Pending / Pod が作られない**: StatefulSet のイベントに `violates PodSecurity "restricted"`（seccompProfile が無い）。名前空間を restricted にするなら `server.podSecurityContext.seccompProfile` を足す。PVC の Pending は WaitForFirstConsumer の待ちで、原因は Pod が作れないこと。
- **Flux の Kustomization が `wait: true` の健全確認で止まり、新しい版に進まない**: 最初の適用（VictoriaLogs が起動できない）で observability が「Reconciliation in progress」のまま固まり、直した版を push しても適用されなかった。`flux suspend/resume` では抜けず、kustomize-controller の再起動（`kubectl -n flux-system rollout restart deploy/kustomize-controller`）で進んだ。
- **Talos のログ送信**: `machine.logging.destinations`（サービスログ）と `KmsgLogConfig`（kernel）。Talos 側は DNS を引けないので、Alloy の Service に固定の ClusterIP（10.96.0.100）を付け、`tcp://10.96.0.100:5170` と `:5171` に送る。ホストのネットワークから ClusterIP に届く（Cilium のソケット LB）。`apply-config` は再起動なしで反映された（ドライランの差分は logging だけ）。
- Alloy で Talos の JSON lines を受けるのは `otelcol.receiver.tcplog`（stabilityLevel を experimental にする）。`otelcol.exporter.loki` が元の 1 行を JSON の `body` に入れるので、`stage.json` を 2 回かける（body を取り出す → body の中のキーを取り出す）。キー `talos-level` のようなハイフン入りは `"\"talos-level\""` と書く。
- **OBI が受け手の無い OTLP メトリクスを送り続ける**: チャートの既定の `otel_metrics_export.endpoint` は `${HOST_IP}:4318`。`endpoint: ""` で止めた。
- **OBI のコンテナに tracefs が無い**（ログに `neither debugfs nor tracefs are mounted`）: ホストの `/sys/kernel/tracing` と `/sys/fs/bpf` を hostPath で見せた。
- Grafana のデータソースのサイドカーは `NAMESPACE` の指定が無く、自分の名前空間（monitoring）の ConfigMap だけを見る。ConfigMap は monitoring に置く。

## OBI でサンプルアプリ（busybox httpd）のトレースが取れない件
- nginx（nginx-unprivileged を同じ sample 名前空間に一時的に置いた）は HTTP スパンが取れて、Alloy（accepted_spans）→ Tempo（TraceQL の検索）まで通った。パイプラインは正常。
- busybox の `httpd`（CGI を使う、接続ごとに fork して処理するサーバー）は、OBI がプロセスを「instrumenting process」として認識し、ProcessAlive のイベントは出るが、**HTTP のスパンが 1 つも出ない**（ゲートウェイ経由でも、Pod 内から 127.0.0.1 でも）。`OTEL_EBPF_TRACE_PRINTER=json` でも ProcessAlive だけ。
- 推測: 接続ごとに生まれて短時間で終わる子プロセスを OBI が追えていない（OBI のプロセス発見は 5 秒間隔のポーリングと clone3 の kretprobe で、busybox は clone を使うと思われる）。確かめきれていない。
- 対処案（親に頼む）: サンプルアプリの HTTP サーバーを、プロセスが常駐するもの（nginx や Go の小さなサーバー）にする。または OBI の対象を、常駐プロセスのアプリ（例: Gateway の Envoy ではなく nginx 系のワークロード）にする。

## 測定
- M3-2 の表は patterns/loki-vs-victorialogs.md。測定用のスクリプトは使い捨て（Python で Loki の query_range と VictoriaLogs の /select/logsql/query を 7 回ずつ叩いて中央値）。

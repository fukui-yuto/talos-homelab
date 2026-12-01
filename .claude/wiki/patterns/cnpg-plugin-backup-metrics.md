# CNPG のバックアップの古さを見るメトリクスはプラグイン方式で名前が違う

- 種別: 失敗（未然に防いだ）
- 問題: CloudNativePG のバックアップが古くなったら鳴るアラートを、よく紹介される `cnpg_collector_last_available_backup_timestamp` で書くと、常に鳴る。
- 原因: Barman Cloud プラグイン（v0.16.0）でバックアップしている場合、コア版のこのメトリクスは非推奨で 0 のまま。時刻はプラグインの `barman_cloud_cloudnative_pg_io_last_available_backup_timestamp`（失敗は `..._last_failed_backup_timestamp`）に出る。
- 対処:
  - 古さは `time() - barman_cloud_cloudnative_pg_io_last_available_backup_timestamp > 26*3600`、失敗は `last_failed > last_available`。
  - WAL のアーカイブは PostgreSQL 由来の `cnpg_pg_stat_archiver_last_failed_time > ..._last_archived_time`。
  - メトリクスが取れなくなったときのために `absent()` のアラートも置く。
  - 書く前に Prometheus で実際の値を見る（`promtool query instant http://localhost:9090 '<式>'` を Prometheus の Pod で）。
- 根拠: raw/2026-12-01-hardening2.md（実測でコア版は 0、プラグイン版は最後のバックアップ時刻）。

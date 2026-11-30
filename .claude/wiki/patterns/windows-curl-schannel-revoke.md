# Windows の curl.exe が自己署名 CA の証明書で「revocation status is unknown」になる

- 種別: 失敗 / 環境
- 問題: `curl.exe --cacert ca.crt https://grafana.home.arpa` が `(60) schannel: the revocation status is unknown` で失敗する。
- 原因: Windows の curl は schannel を使い、証明書が失効していないかを確かめようとする（CRL/OCSP）。cert-manager の自己署名 CA には失効情報の配布点が無いので、確かめられずに失敗する。
- 対処: `--ssl-no-revoke` を付ける。hosts を書き換えずに試すなら、`--resolve host:443:192.168.210.240` で名前と IP を指定する。HTTPRoute を作った直後に 503 が返ったら、数秒待ってからもう一度送る。
- 根拠: raw/2026-11-30-monitoring-sample.md

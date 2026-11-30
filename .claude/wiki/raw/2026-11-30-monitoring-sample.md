# 2026-11-30 手順8〜10（監視・サンプルアプリ・etcd スナップショット）

- kube-prometheus-stack は 93.9.0 にした（94.x は公開から7日未満なので見送った）。values を `helm template` に渡してローカルで描画し、Grafana の HTTPRoute（chart の route.main）が出ることを確かめてから push した。
- Talos では etcd・scheduler・controller-manager の metrics が 127.0.0.1 でしか待ち受けていない。そのまま取りに行くと常に Down の警告が出るので、今は enabled: false にした。kube-proxy は無いので切った。
- Windows の curl.exe で `--cacert` に自己署名 CA を渡すと、`schannel: the revocation status is unknown` で失敗した（CA に CRL の配布点が無いため）。`--ssl-no-revoke` を付けると通った。
- HTTPRoute を作った直後の数秒は 503 が返った（Cilium の Envoy への反映待ち）。少し待ってからもう一度送ると 200 になった。
- サンプルアプリは busybox httpd＋CGI（ConfigMap、defaultMode 0555）で作り、restricted PSA で動いた。Pod を消してもメモが残ることを確かめた。
- etcd のスナップショットは 28MB で、`$HOME\.talos-homelab\backup\` に置いた。
- 別のセッションが同時に docs/runbook.md を書いていたので、そのファイルには触らず、結果をメッセージで渡した。
- etcd の復元（runbook 4.2）を実機で試した。reset で EPHEMERAL を消す → etcd が Preparing になる → bootstrap --recover-from、で全体約6分。スナップショットより後に作った ConfigMap は消え、PVC に後から書いたメモは残った（etcd と PVC で戻る時点がずれる）。イメージも消えるので Pod の立ち上がりに約4分かかった。
- 作り直し訓練（runbook 5）: STATE・EPHEMERAL・u-local-path を消して reset。固定 IP の設定が消えて DHCP の .96 で起動し、ARP の表が古い値のままで約10分見失った（ポート 50000 を探して見つけた）。Cilium の直後は kubelet の CSR を手で承認した。Flux は PAT を待たず、自前の ed25519 鍵を読み取り専用の Deploy Key にし、gotk-components と gotk-sync を直接適用した（1回目は CRD が無いので2回流す）。reset から全部 Ready まで約20分。設計書の検証項目はすべて通った。

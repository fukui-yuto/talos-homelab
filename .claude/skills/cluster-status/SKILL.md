---
name: cluster-status
description: talos-homelab のクラスタの状態を1回で要約して読む。「状態を見て」「動いてる？」「壊れてない？」「Flux が同期したか」「アラート出てる？」「push したあと反映されたか」「作り直したあと」「調子が悪い」のとき、変更を push した後の確認、障害の調査の最初に使う。
---

# クラスタの状態を要約する

まず次の1回で全体をつかむ。個別の `kubectl get` や `flux get` を何回も叩かない（出力が長く、見落としやすい）。

```powershell
.\scripts\cluster-status.ps1          # talosctl health を含む（10〜60 秒）
.\scripts\cluster-status.ps1 -Fast    # health を省く。push 後の反映待ちなど、繰り返し見るとき
```

- 見るもの: Talos の API とヘルス、ノード、Flux（Git・Helm のソース、Kustomization、HelmRelease）、Pod、PVC、発火中のアラート（Watchdog・InfoInhibitor は除く）、cert-manager の証明書、この PC の etcd バックアップ。
- 出力は `[OK]` `[注意]` `[異常]` の1行ずつ。問題のある項目だけ詳細が出る。
- 終了コード: 0=正常 / 1=注意あり / 2=異常あり。

## 読み方と次の一手

| 出力 | 次にやること |
|---|---|
| Talos に届かない | `.\scripts\node.ps1 status`、止まっていれば `start`。Wiki の talos-rebuild-without-usb も見る |
| Flux の `dependency ... is not ready` | 依存元（一番上流）の1件だけを見る。下流はそれが直れば連鎖して直る |
| Flux の `kustomize build failed` で GitHub の取得が失敗 | 一時的な通信失敗のことが多い。1〜2 分待って `flux reconcile ks <名前> --with-source` |
| Pod の `ImagePullBackOff` / `CrashLoopBackOff` | `kubectl -n <ns> describe pod <名前>` と `kubectl -n <ns> logs <名前> --previous` |
| アラート | アラート名で `kubernetes/monitoring/configs/` と kube-prometheus-stack の既定ルールを探す |
| etcd バックアップが古い | `.\scripts\etcd-backup.ps1` |

- 人に見せるときは要約の行をそのまま伝える。画面で見たいと言われたら `https://headlamp.home.arpa`（Flux の同期・リソースの図）と `https://grafana.home.arpa`（メトリクス）を案内する。
- 項目を足すときは、このスクリプトに「1項目 = 1行の要約 ＋ 問題のときだけ詳細」の形で足し、`docs/runbook.md` の 1.2 も合わせる。

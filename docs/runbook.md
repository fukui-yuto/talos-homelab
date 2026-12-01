# 運用手順書（runbook）

E2（Talos ノード）とクラスタを、この Windows PC から操作する手順をまとめる。コマンドは PowerShell。
設定項目やフラグは版で変わるので、版を上げたら公式ドキュメント（context7）で確かめ直し、この文書も直す。

- 対象: Talos 1.14.6 / Kubernetes 1.37.1 / Flux 2.10.1（版の一覧は [architecture.md](architecture.md#9-部品と版)）
- 公開してよい値: ノード `192.168.210.13`（`talos-e2`）、Gateway `192.168.210.240`、LB の範囲 `192.168.210.240〜249`
- 手元だけに置くもの: `%USERPROFILE%\.talos-homelab\`（talosconfig・kubeconfig・controlplane.yaml）、`%APPDATA%\sops\age\keys.txt`（age の秘密鍵）

> 状態の凡例: ✅ 実機で通した ／ 📝 公式ドキュメントで確かめたが未実行（初めて通したら ✅ にして日付を書く）

## 0. いつも最初にやること

```powershell
$env:TALOSCONFIG = "$HOME\.talos-homelab\talosconfig"
$env:KUBECONFIG  = "$HOME\.talos-homelab\kubeconfig"
(Get-Command kubectl -All).Source   # Docker Desktop の古い kubectl が先に来ていないか
```

## 1. 日々の操作

### 1.1 電源・状態 ✅

```powershell
.\scripts\node.ps1 status   # 応答・版・サービス
.\scripts\node.ps1 start    # Wake-on-LAN で起動し、API が応答するまで待つ
.\scripts\node.ps1 stop     # talosctl shutdown
.\scripts\node.ps1 reboot
```

API が応答せず固まったときだけ、本体の電源ボタンで入れ直す。

### 1.2 健全性の確認（まとめて） ✅

まず要約を1回見る。`[異常]` `[注意]` の項目だけ詳細が出る（終了コード 0=正常 / 1=注意 / 2=異常）。画面で見るなら Headlamp（6.3）。

```powershell
.\scripts\cluster-status.ps1          # Talos・ノード・Flux・Pod・PVC・アラート・証明書・etcd バックアップ
.\scripts\cluster-status.ps1 -Fast    # talosctl health を省く（push 後の反映待ちなど）
```

個別に掘るときのコマンド:

```powershell
talosctl -n 192.168.210.13 health
kubectl get nodes -o wide
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status --brief
flux check
flux get sources git -A
flux get kustomizations -A
flux get helmreleases -A
kubectl get pods -A --field-selector=status.phase!=Running,status.phase!=Succeeded
kubectl top nodes
```

### 1.3 ログを見る

```powershell
talosctl -n 192.168.210.13 dashboard            # 画面で全体を見る（q で終了）
talosctl -n 192.168.210.13 dmesg | Select-String -Pattern 'nvme|xfs|error' | Select-Object -Last 30
talosctl -n 192.168.210.13 logs kubelet --tail 50
talosctl -n 192.168.210.13 service              # Talos のサービス一覧
flux logs --level=error --since=1h
```

NVMe の不具合（[hardware.md](hardware.md#crucial-p2phison-系の不具合と対策2026-11-30)）が再発していないかは `dmesg` の `nvme` / `xfs` で見る。

## 2. 変更を入れる

### 2.1 Kubernetes 側（Flux 経由） ✅

1. `kubernetes/` 以下を編集する（構成は [kubernetes/README.md](../kubernetes/README.md)）。
2. 秘密は `*.sops.yaml` にして `sops -e -i <file>` で暗号化してから置く。
3. `gitleaks git --no-banner` で漏れがないか確かめ、コミットして push する。
4. すぐ反映させたいとき:

```powershell
flux reconcile source git flux-system
flux reconcile kustomization infrastructure --with-source
flux get kustomizations -A
```

手で `kubectl apply` したものは、Flux 管理のものなら次の同期で戻される。試しに手で触るときは `flux suspend kustomization <名前>` で止め、終わったら `flux resume` する。

### 2.2 Talos 側（machine config のパッチ） ✅

```powershell
# talos/patches/*.yaml を編集したあと
.\scripts\gen-config.ps1                       # 復号 → 生成 → validate
talosctl -n 192.168.210.13 apply-config --file $HOME\.talos-homelab\controlplane.yaml --dry-run
talosctl -n 192.168.210.13 apply-config --file $HOME\.talos-homelab\controlplane.yaml
```

`--dry-run` で差分と「再起動が要るか」を先に見る。

## 3. 版を上げる

順番は「Talos → Kubernetes → Cilium → その他のチャート」。1つずつ上げ、上げるたびに 1.2 の確認をする。
公開から 7 日未満の版は使わない（全体の決まり）。互換表（Cilium の対応 Kubernetes 版など）を先に確かめる。

### 3.1 Talos 📝

Talos 1.14 からインストーラーは Image Factory のものだけになった。スキーマ ID は [talos/README.md](../talos/README.md#image-factory) のものを使う（拡張と NVMe のカーネル引数が入っている）。

```powershell
talosctl -n 192.168.210.13 etcd snapshot "$HOME\.talos-homelab\backup\etcd-$(Get-Date -Format yyyyMMdd-HHmm).snapshot"   # 先にバックアップ
talosctl -n 192.168.210.13 upgrade --image factory.talos.dev/metal-installer/<スキーマID>:v<新しい版>
```

- シングルノードなので drain（既定で有効）で全 Pod が止まり、再起動後に戻る。local-path の PVC を使う Pod は同じノードに戻るので問題ない。
- 上げたら `talos/README.md` と `talos/patches/disk.yaml`（`installer.image`）の版を直す。talosctl も同じ版に合わせる。

### 3.2 Kubernetes 📝

```powershell
talosctl -n 192.168.210.13 upgrade-k8s --to <新しい版> --dry-run   # 計画だけ見る
talosctl -n 192.168.210.13 upgrade-k8s --to <新しい版>
```

上げたら kubectl も合わせ、`talos/README.md` の版を直す。

### 3.3 Helm チャート（Cilium・cert-manager など） ✅

`kubernetes/**/helmrelease.yaml` の `version` を変えて push するだけ。Cilium はリリースノートの「Upgrade notes」を必ず読む（values の名前が変わることがある）。

## 4. バックアップと復元

### 4.1 etcd のスナップショット ✅（2026-11-30、約28MB）

```powershell
New-Item -ItemType Directory -Force "$HOME\.talos-homelab\backup" | Out-Null
talosctl -n 192.168.210.13 etcd snapshot "$HOME\.talos-homelab\backup\etcd-$(Get-Date -Format yyyyMMdd-HHmm).snapshot"
```

ふだんは `.\scripts\etcd-backup.ps1` を使う。上と同じ場所に保存し、14日（`-KeepDays`）より古いものを消す ✅（2026-11-30）。

出力の hash・revision・total keys を控える。置き場所は PC（SSD が 1 枚なので、ノードの中に置かない）。

### 4.2 etcd から復元する ✅（2026-11-30）

etcd が壊れた・データが消えたとき。シングルノードなので、復元すると「スナップショットを取った時点」に戻る。

```powershell
# 1) etcd のデータを消して再起動（etcd が動いていない状態で使う）
talosctl -n 192.168.210.13 reset --graceful=false --reboot --system-labels-to-wipe=EPHEMERAL
# 2) etcd が Preparing になるまで待つ
talosctl -n 192.168.210.13 service etcd
# 3) スナップショットから bootstrap
talosctl -n 192.168.210.13 bootstrap --recover-from=$HOME\.talos-homelab\backup\<ファイル名>.snapshot
```

EPHEMERAL（`/var`）を消してもユーザーボリューム `local-path`（PVC のデータ）は消えない。

2026-11-30 に実機で試した結果（スナップショットの前後に目印の ConfigMap を 1 つずつ作り、後のほうが消えることで確かめた）:

- 所要時間は約 6 分。reset から etcd が Preparing になるまで約 1 分、bootstrap からノードが Ready になるまで約 1 分。そのあと全 Pod が Running になるまで約 4 分かかった（EPHEMERAL と一緒にコンテナイメージも消えるので、すべて取り直しになる）。
- スナップショットより後に作った Kubernetes のオブジェクトは消える。PVC の中身は消えないので、スナップショットより後に書いたデータも残る（etcd と PVC で戻る時点がずれることに注意）。
- Flux の Kustomization は依存の順に Ready に戻る。待てない場合は `flux reconcile ks <名前>` で早められる。
- 終わったら `talosctl -n 192.168.210.13 health` と `flux get ks` で確かめる。

### 4.3 PVC のデータ

Velero（Kopia）が毎日 20:30 に namespace 単位で S3（この PC）へ取り、DB は CloudNativePG が 20:00 に取る。取り方と戻し方は [9 章](#9-データとバックアップm5)。

## 5. 作り直す（ゼロから同じ状態へ） ✅（2026-12-01 データ込み、約20分半）

学習の目的は「壊して作り直せる」こと。2026-11-30 に通しで成功し、2026-12-01 にデータ込みでもう一度通した（M5-3）。

| 手順 | 2026-12-01 の時間 |
|---|---|
| 事前（目印・Velero と CNPG の手動バックアップ・etcd スナップショット） | 約4分 |
| reset → DHCP の IP 探し | 約8分（`.13` を探索から外していた無駄。DHCP が `.13` を返すこともある） |
| apply-config → bootstrap → ノード Ready | 約2分 |
| Gateway API の CRD と Cilium | 約1分 |
| Flux の投入（sops-age、flux-system の apply 2回、deploy key） | 約1.5分 |
| 全 15 段が Ready | 約7分 |
| sample を Velero で戻す | 約1.5分 |

**作り直す前に**: PC の S3 サーバー（9.1）が動いていること、Velero と CNPG の手動バックアップが completed であること、Gatus の DB の世代（下の 7）を1つ進めて push してあること。

1. **消す**: STATE（machine config）・EPHEMERAL（`/var`・etcd・イメージ）・`u-local-path`（PVC のデータ）だけを消す。インストール済みの Talos とブート領域は残るので、USB なしでメンテナンスモードで起動し直す。
   ```powershell
   talosctl -n 192.168.210.13 reset --graceful=false --reboot --system-labels-to-wipe=STATE --system-labels-to-wipe=EPHEMERAL --system-labels-to-wipe=u-local-path --wait=false
   ```
   - **素の `talosctl reset` は使わない**: 既定の `--wipe-mode all` はディスク全体（ブート領域も）を消すので、USB の ISO を挿さないと起動しなくなる（[talos/README.md](../talos/README.md#image-factory)。抜き忘れに注意: [Wiki](../.claude/wiki/patterns/talos-usb-halt-if-installed.md)）。
   - **IP が変わる**: STATE を消すと固定 IP の設定も消えるので、メンテナンスモードでは DHCP のアドレスになる（2026-11-30 は `192.168.210.96`）。ARP の表は古い値が残っていて当てにならないので、ポート 50000 を探す:
     ```powershell
     # .13 も含めて探す。証明書が unknown authority で返るならメンテナンスモード
     1..254 | ForEach-Object -Parallel { $ip="192.168.210.$_"; $c=New-Object Net.Sockets.TcpClient; try { if($c.ConnectAsync($ip,50000).Wait(800) -and $c.Connected){ $ip } } catch {} finally { $c.Dispose() } } -ThrottleLimit 64
     ```
2. **設定を入れる**: `.\scripts\gen-config.ps1`（talos/patches/ の logging・user-namespaces 込みで作り直してよい） → `talosctl apply-config --insecure -n <DHCP の IP> -e <DHCP の IP> --file $HOME\.talos-homelab\controlplane.yaml`。適用すると固定 IP（.13）に戻るので、以降は .13 で `bootstrap` → `kubeconfig`（[talos/README.md](../talos/README.md#設定の生成と適用)）。
3. **Cilium と CRD**: Gateway API の CRD（v1.6.3）を先に入れてから、[Cilium の README](../kubernetes/infrastructure/controllers/cilium/README.md#初回手動のインストール) のとおり helm で入れる（Flux より前に CNI が要る）。
   - `kubectl exec` / `logs` が `remote error: tls: internal error` になるのは、kubelet の serving 証明書の CSR が未承認だから。承認する仕組み（kubelet-serving-cert-approver）は Flux が後で入れるので、それまでは手で承認する: `kubectl get csr -o name | ForEach-Object { kubectl certificate approve $_ }`
4. **Flux**: 下の 5.1
5. **待つ**: `flux get kustomizations -A` が全部 Ready になるまで（2026-12-01 は全 15 段で約7分）。`kubectl get pods -A` で全部 Running を確かめる
6. **PC 側**: 名前解決と CA の信頼（6 章）。CA は作り直すと別物になるので入れ直す
7. **データを戻す**:
   - **Gatus の DB（CNPG）**: 何もしなくてよい。`kubernetes/data/configs/gatus/cluster.yaml` は `bootstrap.recovery` で、Flux が適用すると S3 から戻る。読む元は `externalClusters` の `serverName`、書く先はプラグインの `serverName`（例: 読む元 `gatus-db` → 書く先 `gatus-db-g2`）。**作り直すたびに両方を1世代進めてから push する**（空の DB が古い世代の WAL のアーカイブに書いて衝突するのを防ぐ）。S3 に何も無い最初の1回だけは `initdb`。
   - **sample（Velero）**: 9.3 のとおり `flux suspend ks apps` → namespace sample を消す → Restore → `flux resume ks apps`。新しいクラスタでも Velero は S3 の古い Backup を自動で読む。restore helper の initContainer は既定で requests が付くので、requests 必須の VAP に拒否されない。
   - Git Bash から `kubectl exec` にパスを渡すときは `MSYS_NO_PATHCONV=1` を付ける。
8. **確かめる**: `.\scripts\cluster-status.ps1 -Fast` が「すべて正常」（2026-12-01: Flux 44 件同期、Pod 48 個正常、PVC 8 個 Bound、アラートは Watchdog のみ、Prometheus のターゲット 26 件 up）

### 5.1 Flux を入れ直す ✅（2026-11-30、PAT なし）

PAT を使わず、**自分で作った SSH 鍵を読み取り専用の Deploy Key にして**、リポジトリにある Flux の部品と同期の設定をそのまま適用する。`flux bootstrap` はリポジトリへの書き込み（と PAT）が要るが、`kubernetes/clusters/homelab/flux-system/` が既にあるので不要。鍵の秘密側はリポジトリの外（`%USERPROFILE%\.talos-homelab\flux-deploy-key`）に置く。

```powershell
# age の秘密鍵を Secret にする（キー名は .agekey で終わること）
kubectl create namespace flux-system
kubectl -n flux-system create secret generic sops-age --from-file=age.agekey="$env:APPDATA\sops\age\keys.txt"

# Flux の部品（CRD とコントローラー）。1回目は CRD がまだ無いので GitRepository/Kustomization だけ失敗する → もう一度流す
kubectl apply --server-side -k kubernetes/clusters/homelab/flux-system
kubectl apply --server-side -k kubernetes/clusters/homelab/flux-system

# Git の認証（鍵と GitHub の known_hosts を Secret flux-system に入れる）
flux create secret git flux-system --url=ssh://git@github.com/fukui-yuto/talos-homelab --private-key-file="$HOME\.talos-homelab\flux-deploy-key"
flux reconcile source git flux-system
```

鍵を作り直すとき（鍵を無くした・漏れた）は Bash で:

```bash
ssh-keygen -q -t ed25519 -N '' -C flux-talos-homelab -f ~/.talos-homelab/flux-deploy-key
GH_TOKEN=$(gh auth token --user fukui-yuto) gh repo deploy-key add ~/.talos-homelab/flux-deploy-key.pub -R fukui-yuto/talos-homelab --title "flux-system (homelab, 自前の鍵)"
GH_TOKEN=$(gh auth token --user fukui-yuto) gh repo deploy-key list -R fukui-yuto/talos-homelab   # 古い鍵は delete で消す
```

- 以前の `flux bootstrap github` が作った Deploy Key は、bootstrap に使った PAT にひもづく（PAT を失効させると止まる、と Flux の文書にある）。この方法なら PAT を使わないので、その心配がない（[roadmap.md](roadmap.md) の R0）。
- Flux の版を上げるときは `flux install --export > kubernetes/clusters/homelab/flux-system/gotk-components.yaml` で書き出して push する。

## 6. Windows PC 側の準備

### 6.1 名前解決（hosts） ✅/📝

PC の DNS を LAN 向け DNS（[10.1](#101-lan-向け-dns)）に向けないあいだは、管理者の PowerShell で hosts に足す。サービスを足したら行も足す。

```powershell
Add-Content -Path C:\Windows\System32\drivers\etc\hosts -Value "192.168.210.240 grafana.home.arpa sample.home.arpa headlamp.home.arpa"
Resolve-DnsName grafana.home.arpa
```

### 6.2 自己署名 CA を信頼する 📝

- CA を Windows に入れる前に確かめたいときは `curl.exe --cacert <ca.crt> --ssl-no-revoke https://grafana.home.arpa`。Windows の curl（schannel）は `--ssl-no-revoke` が無いと「revocation status is unknown」で失敗する（自己署名 CA には失効情報の配布先が無いため）。
- HTTPRoute を作った直後の数秒は 503 が返る。少し待ってからやり直す。


```powershell
$b64 = kubectl -n cert-manager get secret homelab-root-ca -o jsonpath='{.data.ca\.crt}'
[IO.File]::WriteAllBytes("$HOME\.talos-homelab\homelab-root-ca.crt", [Convert]::FromBase64String($b64))
Import-Certificate -FilePath "$HOME\.talos-homelab\homelab-root-ca.crt" -CertStoreLocation Cert:\CurrentUser\Root
curl.exe -I https://grafana.home.arpa
```

- 公開してよいのは証明書（`ca.crt`）だけ。秘密鍵（`tls.key`）は取り出さない。
- 作り直したら古い CA を消す: `Get-ChildItem Cert:\CurrentUser\Root | Where-Object Subject -like '*homelab root CA*' | Remove-Item`

### 6.3 各サービスの入り方 ✅

| サービス | URL | 入り方 |
|---|---|---|
| Grafana | `https://grafana.home.arpa` | ユーザー `admin`。パスワードは SOPS の Secret `monitoring/grafana-admin`（下のコマンド） |
| サンプルのメモ帳 | `https://sample.home.arpa` | 認証なし。データは PVC `sample/sample-data`（1Gi） |
| Headlamp（クラスタの画面） | `https://headlamp.home.arpa` | ServiceAccount のトークンを貼る（下のコマンド）。閲覧用と運用用の2つ |

```powershell
$b64 = kubectl -n monitoring get secret grafana-admin -o jsonpath='{.data.admin-password}'
[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($b64))
```

Headlamp のトークンは保存せず、使うたびに期限付きで発行する（期限が切れたら発行し直す）。

```powershell
kubectl -n headlamp create token headlamp-viewer --duration=8h     # 閲覧だけ（Secret は見えない）
kubectl -n headlamp create token headlamp-operator --duration=1h   # 閲覧＋Flux の reconcile・suspend・resume、Deployment の再起動
```

- 左のメニューの「Flux」で Kustomization・HelmRelease・ソースの Ready と直近のエラーが見られる。Flux が管理するリソースは、画面からの編集・削除が隠される（Git で直す）。
- 削除や作成など強い操作は、画面ではなく Git か `kubectl`（管理者の kubeconfig）で行う。
- トークンを漏らしたら `kubectl -n headlamp delete sa headlamp-operator`。Flux が作り直し、それまでに発行したトークンは無効になる。

Talos ではコントロールプレーンの一部（etcd・scheduler・controller-manager・kube-proxy）を Prometheus から見ていない（kube-proxy は無く、他は Talos の作りで外から取れないため既定の監視を切った）。それ以外のターゲットはすべて up になっていれば正常。

**ダッシュボード**（Grafana の左の Dashboards。Git の `kubernetes/monitoring/dashboards/` から配られる）

| フォルダ | 何を見るか |
|---|---|
| Homelab → **ホームラボ概要** | まずここ。上の段（ノード・CPU・メモリ・ディスク・Flux の未同期・Ready でない Pod・発火中のアラート・証明書の残り日数）が全部緑なら問題なし。色の付いた枠をクリックすると詳しい画面へ。下の表に問題のあるものの名前が出る |
| Flux | 同期の状態（Cluster Stats）、reconcile の時間・失敗・コントローラーの負荷（Control Plane） |
| Cilium | agent・operator の状態、Hubble の通信量・drop・DNS（名前空間別もある） |
| cert-manager | 証明書の Ready と期限 |
| Kubernetes | kube-prometheus-stack の既定（ノード・Pod・名前空間ごとのリソース） |

- 画面で編集しても保存できない（Git が正）。直すときは Grafana の Export で JSON を取り、ファイルを置き換えて push する。出典と版は [dashboards/README.md](../kubernetes/monitoring/dashboards/README.md)。
- Flux のリソースの状態は kube-state-metrics が CR を読んで出す（`gotk_resource_info`）。Flux の画面が空なら、Prometheus の Targets で `podMonitor/monitoring/flux-system` と kube-state-metrics が up か見る。

## 7. 秘密情報

| 起きたこと | やること |
|---|---|
| 新しい秘密を足す | `*.sops.yaml` の名前で作り、`sops -e -i` で暗号化。`kubernetes/` 以下は `data` / `stringData` だけ暗号化される（`.sops.yaml` のルール） |
| 中身を変える | `sops <file>` でエディタが開く（保存すると暗号化し直す） |
| age の秘密鍵を失くした | パスワードマネージャーの控えから `%APPDATA%\sops\age\keys.txt` に戻す。控えも無いなら、Talos の秘密（`talos/secrets.sops.yaml`）を作り直す＝クラスタを作り直す |
| 秘密をコミットしてしまった | push 前なら履歴から消す。push 後は**その秘密を作り直す**（履歴の書き換えだけでは不十分）。Talos の秘密なら `gen secrets` からやり直し |
| 検査のフックで止まった | `--no-verify` で回避しない。表示された理由を直す。誤検知なら行末に `# gitleaks:allow`。手で確かめるなら `bash scripts/check-secrets.sh --staged` |
| 新しくクローンした | `pwsh scripts/setup-hooks.ps1` でフック（コミット前・push 前の検査）を有効にする |
| SaaS のトークンを使いたい（Cloudflare など） | 平文で書かない。Kubernetes の Secret を `*.sops.yaml` で作って暗号化する（平文の `kind: Secret` は検査で止まる） |

## 8. 困ったとき（症状 → 見る所）

過去に起きた失敗と対処は Wiki にある（[.claude/wiki/index.md](../.claude/wiki/index.md)）。

| 症状 | まず見る所 |
|---|---|
| etcd / kubelet が Preparing のまま | `talosctl dmesg` の nvme/xfs エラー → [crucial-p2-write-zeroes](../.claude/wiki/patterns/crucial-p2-write-zeroes.md) |
| USB から起動して Booting のまま | [talos-usb-halt-if-installed](../.claude/wiki/patterns/talos-usb-halt-if-installed.md) |
| sops が "no matching creation rules" | [sops-path-regex-windows](../.claude/wiki/patterns/sops-path-regex-windows.md) |
| ノードが NotReady | `cilium-dbg status`。Cilium の Pod が動いているか |
| Flux の GitRepository が Ready=False | `flux get sources git -A` のメッセージ。DNS（`lookup github.com ... server misbehaving`）なら CoreDNS と Cilium、認証なら Deploy Key（5.1 の注意） |
| HelmRelease が失敗 | `flux get helmreleases -A`、`kubectl -n <ns> describe helmrelease <名前>`。直したら `flux reconcile helmrelease <名前> -n <ns> --force` |
| LB の IP が `<pending>` | `kubectl get ciliumloadbalancerippool`、範囲の空き。L2 アナウンスは `eno1` 限定 |
| ブラウザで証明書エラー | 6.2 の CA を入れたか。作り直した後なら CA が変わっている |
| `*.home.arpa` が開けない | 6.1 の hosts。`kubectl -n gateway get gateway homelab` が Programmed=True か |
| hubble-ui が ImagePullBackOff | Pod を消して取り直す（[Cilium の README](../kubernetes/infrastructure/controllers/cilium/README.md)） |
| 既定拒否を入れた namespace（`headlamp`・`sample`）で画面が開かない・取得に失敗する | `kubectl -n kube-system exec ds/cilium -c cilium-agent -- hubble observe --namespace <ns> --verdict DROPPED --last 50` で落ちた相手とポートを見て、その namespace の `networkpolicy.yaml` に許可を足す。外部の名前（toFQDNs）なら `hubble observe --namespace <ns> --protocol dns` で実際に引いた名前を確かめる |
| Velero の Backup が取れていない・復元しても空 | [9.3](#93-velero-の復元) の `podvolumebackups` が0件なら hostPath の PV を飛ばしている。PC の S3（9.1）が起きているかも見る |
| Kyverno にポリシーを入れると拒否される | 旧形式の `kyverno.io/v1` ClusterPolicy は 1.20 で作れない（[10.4](#104-ポリシーのラベル)） |
| MCP が認証エラー | トークンが7日で切れた。`pwsh scripts/mcp-kubeconfig.ps1`（[10.5](#105-ai-から読むmcp)） |
| `hostUsers: false` の Pod が ContainerCreating のまま | Talos の sysctl（[10.6](#106-talos-のパッチ)） |
| Pod が OOMKilled・Evicted・Pending | OOMKilled は `kubectl -n <ns> describe pod <名前>` の Last State と `kubectl top pods -n <ns> --containers` を比べ、Grafana で `max_over_time(container_memory_working_set_bytes{pod="<名前>"}[7d])` を見て limits を上げる。Evicted・Pending は `kubectl describe node talos-e2` の Allocated resources（requests の合計）と Events。優先度は `kubectl get pc`（基盤 homelab-infra > アプリ homelab-apps。値の根拠は各 values のコメント） |
| ポリシーが効いているか | `kubectl get cnp -A`（VALID が True か）、`kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg endpoint list` の POLICY (ingress/egress) ENFORCEMENT が Enabled か |

## 9. データとバックアップ（M5）

### 9.1 バックアップ先の S3（この Windows PC）
- 仕組み: rclone v1.76.0 の `rclone serve s3` を 127.0.0.1:39001 だけで待ち受けさせ、外からは python の TCP 中継（`scripts/tcp-relay.py`、0.0.0.0:39000）が受けて渡す。新しい exe を 0.0.0.0 で待ち受けさせると Windows の許可画面が出て、管理者なしでは通せないため（python には既存の許可規則がある）。選定の理由は [Wiki](../.claude/wiki/raw/2026-12-01-data.md)（Garage は Windows の公式バイナリが無く、MinIO のコミュニティ版は 2025-10 でリリースが止まっている）。
- バケット: `cnpg-backups`、`velero`。データは `%USERPROFILE%\.talos-homelab\s3\`、鍵は `%USERPROFILE%\.talos-homelab\s3.env`（どちらもリポジトリの外）。
- 初回: `.\scripts\setup-s3-server.ps1` → `.\scripts\register-s3-task.ps1`（ログオン時に起動するタスク `talos-homelab-s3`）。
- 起動 / 停止: `Start-ScheduledTask talos-homelab-s3` / `Stop-ScheduledTask talos-homelab-s3`（rclone と中継が両方止まる）。削除は `Unregister-ScheduledTask talos-homelab-s3 -Confirm:$false`。
- ログ: `~\.talos-homelab\s3-server.log`。
- 動作確認: Pod から `curl http://192.168.210.81:39000/` が 403 を返せば生きている。Gatus でも「バックアップ先の S3（PC）」として監視している。
- 鍵を作り直したら、SOPS の Secret 2 つ（`kubernetes/data/controllers/velero/s3-credentials.sops.yaml`、`kubernetes/data/configs/gatus/s3-credentials.sops.yaml`）も作り直す。
- PC が寝ている間は、WAL は DB の側に溜まる。毎日のバックアップは PC が起きている 20:00（CNPG）/ 20:30（Velero）JST が前提。作り直し訓練の前に、S3 のタスクが動いているか確かめる。

### 9.1.1 別のディスクへの写し
- `scripts/copy-backup-offdisk.ps1` が毎日 21:30（タスク `talos-homelab-offdisk-copy`）に、S3 のデータと etcd のスナップショットを **別の物理ディスク（WD 3TB HDD）の `I:\talos-homelab-backup\{s3,etcd}`** へ `rclone sync` で写し、`rclone check` で一致を確かめる。ログは `~\.talos-homelab\backup\offdisk.log`。
- 元から消えた・上書きされたファイルは `_deleted\<s3|etcd>\yyyyMMdd\` に移して30日残す（元が壊れても写しまで消えない）。元が0件のときは写さずに失敗する。
- 失敗したら（etcd のバックアップも）ntfy の `homelab-backup` に通知する。通知の失敗はバックアップの失敗にしない。
- 戻すとき: `rclone copy I:\talos-homelab-backup\s3 %USERPROFILE%\.talos-homelab\s3` で S3 を戻してから 9.2・9.3 の手順へ。
- 同じ PC の中なので、PC ごと失う災害（盗難・火災）には効かない。PC が寝ている間は動かない（起きたときに動く）。

### 9.2 CloudNativePG の時点指定の復元
作り直したときの自動の復元は 5 章の手順7。ここは「ある時点に戻したい」ときの手順。

1. `gatus` namespace に新しい名前の Cluster を作る（ObjectStore は `gatus-store`、serverName は元の Cluster 名 `gatus-db`）。

```yaml
bootstrap:
  recovery:
    source: origin
    recoveryTarget:
      targetTime: "2026-11-30T15:49:09Z"   # 必ずタイムゾーン付き
externalClusters:
  - name: origin
    plugin:
      name: barman-cloud.cloudnative-pg.io
      parameters:
        barmanObjectName: gatus-store
        serverName: gatus-db
```

2. 起動したら `kubectl -n gatus exec <名前>-1 -c postgres -- psql -U postgres -d gatus -c '...'` で中身を確かめる。
3. 確かめ終わったら復元用の Cluster を消す。

### 9.3 Velero の復元
- namespace 単位で取る Backup には `defaultVolumesToFsBackup: true` が必須。
- 取れたかは `kubectl -n velero get podvolumebackups.velero.io` が1件以上あるかで見る（0件なら hostPath の PV を飛ばしている。StorageClass local-path は `defaultVolumeType: local` にしてある）。
- namespace を消して戻す前に `flux suspend ks apps`、終わったら `flux resume ks apps`。
- 復元は `Restore` に `backupName` を指定して作る。
- `kubectl get backup` は CNPG のものと衝突するので `backups.velero.io` と書く。

## 10. 運用の追加（M2〜M8 で入れたもの）

### 10.1 LAN 向け DNS
- クラスタ内の CoreDNS（`kubernetes/platform/dns/`）が `192.168.210.241:53` で `*.home.arpa → 192.168.210.240` を返し、それ以外は上流（ルーター → 1.1.1.1）へ転送する。ルーターの設定は触れないので、**PC やスマホの DNS を `192.168.210.241` に向ける**と hosts の行が要らなくなる。
- Windows: アダプターの DNS を手で変える（管理者）。`Resolve-DnsName grafana.home.arpa -Server 192.168.210.241` で先に確かめる。スマホは Wi-Fi の設定で DNS を手動にする。
- 戻すときは DNS を自動に戻す。E2 が止まっていると、その DNS だけを向けた機器は名前が引けなくなる点に注意（上流の DNS を2番目に足しておく）。
- 公式イメージは capabilities を drop ALL にするとファイルケイパビリティで `exec /coredns: operation not permitted` になる。`NET_BIND_SERVICE` を足し、待ち受けは 1053、Service が 53 に見せる。

### 10.2 通知
- 送り先はクラスタ内の **ntfy**（v2.38.1、`kubernetes/platform/ntfy/`、`https://ntfy.home.arpa`）。2026-12-01 に webhook-sink から替えた。外部のサービスは使わない。
  | トピック | 送り元 | 形 |
  |---|---|---|
  | `homelab-alerts` | Alertmanager（Watchdog と InfoInhibitor は送らない） | ntfy 組み込みのテンプレート `alertmanager` |
  | `homelab-flux` | Flux の Alert `flux-errors`（error だけ） | Provider に ntfy 型が無いので generic ＋ ntfy 側のテンプレート `flux.yml` |
  | `homelab-status` | Gatus（3回失敗で通知、2回成功で復旧） | Gatus 組み込みの ntfy |
  | `homelab-backup` | PC のバックアップのスクリプト（失敗したときだけ） | `scripts/notify-ntfy.ps1` |
- 読み書きは匿名（LAN 内だけ。通知に秘密を載せない）。信頼できない機器が LAN に増えたら `deny-all` とトークンに替える。
- **スマホ**: CA（`homelab-root-ca`）を入れる → ntfy アプリでサーバーに `https://ntfy.home.arpa` を指定 → 4つのトピックを購読。Android はアプリの電池の最適化を外す。家の Wi-Fi の外では届かない（戻ると72時間分を受け取る）。
- **PC から送る・読む**: `curl.exe --ssl-no-revoke --cacert $HOME\.talos-homelab\homelab-root-ca.crt --resolve ntfy.home.arpa:443:192.168.210.240 -d "本文" https://ntfy.home.arpa/homelab-alerts`。読むのは `.../homelab-alerts/json?poll=1&since=1h`。CA のファイルは `kubectl -n cert-manager get secret homelab-root-ca -o jsonpath='{.data.ca\.crt}'` を base64 で戻して作る（公開鍵だけ）。
- **通しの確認**（2026-12-01 に4経路とも届くことを確かめた）: Alertmanager は `kubectl -n monitoring exec alertmanager-kube-prometheus-stack-alertmanager-0 -c alertmanager -- amtool alert add テスト名 severity=warning --alertmanager.url=http://localhost:9093`。Flux は存在しないパスを指す Kustomization を一時的に作る（届いたら消す）。Loki の ruler は ConfigMap `loki-rules` に一時的なルールを足す（Flux が次の同期で消す）。Prometheus のルールは、本番と同じ式で閾値だけ下げた PrometheusRule を kubectl で一時的に入れ、届いたら消す（Git には入れない）。
- Flux の Alert は、HelmRelease を **namespace ごと**に書く必要がある（`name: "*"` は Alert と同じ namespace だけ）。HelmRelease を置く namespace を増やしたら `flux-notify.yaml` にも足す。
- Alertmanager は `alertmanager.config` を丸ごと置き換える（既定の inhibit_rules も書き直している）。

### 10.3 Renovate
- `.github/workflows/renovate.yml` が毎週月曜 6:00 JST と手動（`workflow_dispatch`）で動く。設定は `renovate.json`。
- 自分で書く image は `repo:tag@sha256:<index のダイジェスト>` にする（ダイジェストはレジストリの API で取り、推測しない）。Renovate は kubernetes manager と custom regex で版とダイジェストを一緒に更新する。HelmRelease の values に `tag: "版@sha256:..."` を書くときは、直前の行に `# renovate: depName=<image>` を置く。`flux-system/gotk-components.yaml` は生成物なので対象外。
- **Actions の `GITHUB_TOKEN` で作った PR では、他の workflow（validate など）が自動で走らない**（GitHub の仕様）。PR のチェックが出ないときは、`validate` を手動で実行してから確かめる。
- リポジトリ設定「Actions が PR を作成・承認できる」を有効にしてある（`gh api -X PUT repos/<repo>/actions/permissions/workflow` を `--input` の JSON で送る。`-F` だと反映されなかった）。
- `repository-changed` で中断して PR も Issue も作らない（workflow は成功扱い）ときは、まず手動実行で `logLevel=debug` を選んでログを見る。実行中に main が動いた場合のほか、**権限不足（`integration-unauthorized`）もこの名前で報告される**。permissions に `statuses: write` が要る（2026-12-01 に足した）。
- PR の確かめ方: `GITHUB_TOKEN` の PR では CI が走らないので、ブランチを手元に取って `bash scripts/validate-manifests.sh` → マージ → `flux reconcile ks <段> --with-source` で反映を見る（2026-12-01、PR #2 で確認）。
- `scripts/vendor-remote.sh` の版を上げる PR（例: Gateway API）は、Renovate が版の行だけを変えるので、ブランチでスクリプトを実行して `vendor/` の差分を足してからマージする（CI の取り込み忘れの検査で落ちる）。Gateway API は Cilium が対応している版か、Cilium のリリースノートで先に確かめる。確かめ方の例（2026-12-01 の v1.7.0）: ① クラスタの CRD の `status.storedVersions` がすべて新しい CRD にも残るか（消えると適用が失敗する） ② Cilium がビルドに使った版（`gh api repos/cilium/cilium/contents/go.mod?ref=<版>` の `sigs.k8s.io/gateway-api`） ③ リリースノートの Breaking Changes が standard チャネルに及ぶか。Cilium より新しい版でも①と③が問題なければ、新しい項目が無視されるだけで動く。
- 外部マニフェスト（Gateway API の CRD）は `vendor/` に取り込み済み。`scripts/vendor-remote.sh` の版の行を Renovate が書き換え、CI が取り込み忘れを落とす。

### 10.4 ポリシーのラベル

| ラベル（namespace に付ける） | 効果 |
|---|---|
| `homelab.dev/policy=enforced` | VAP（`latest` タグ禁止・requests 必須）と MAP（既定ラベルの付与）の対象になる |
| `homelab.dev/default-deny=true` | Kyverno の GeneratingPolicy が、既定拒否（DNS だけ許可）の NetworkPolicy を自動で作る |

- 拒否されたときは、メッセージ（`denied request: ...`）に理由が出る。VAP の段階は `validationActions` が `[Warn, Audit]`（警告だけ）→ `[Deny, Audit]`（拒否）。
- Kyverno 1.20 は旧形式の `kyverno.io/v1` ClusterPolicy を受け付けない。`policies.kyverno.io/v1` の `GeneratingPolicy` などで書く。署名検証（`ImageValidatingPolicy`）は今は Audit。
- 脆弱性の結果は Trivy Operator（Grafana のダッシュボード）で見る。
- 使い分けは [Wiki: vap-vs-kyverno](../.claude/wiki/patterns/vap-vs-kyverno.md)。

### 10.5 AI から読む（MCP）
- `.mcp.json` の `kubernetes-readonly`（`kubernetes-mcp-server@0.1.3`、`scripts/mcp/kubernetes-mcp-server.toml` で `read_only = true`・Secret を扱わない）。クラスタ側の権限は `ai/mcp-readonly` の ServiceAccount（get/list/watch だけ。Secret・pods/exec・トークン発行なし。`kubernetes/ai/mcp/rbac.yaml`）。
- kubeconfig の作成と更新: `pwsh scripts/mcp-kubeconfig.ps1`。`%USERPROFILE%\.talos-homelab\mcp-kubeconfig` に、**期限 7日（168時間）のトークン**で書く。Claude Code で認証エラーが出たら、再実行して MCP を再接続する。
- 初回は Claude Code で `.mcp.json` のサーバーを承認する。クラスタを作り直したら、権限が戻ってから kubeconfig を作り直す。
- 試すとき: 「失敗している Pod は？」は答えが返り、Secret の取得や Pod の削除は `Forbidden`。

### 10.6 Talos のパッチ
- `scripts/gen-config.ps1` が適用するパッチ: `common.yaml`、`network.yaml`、`disk.yaml`、`logging.yaml`（Talos のログを Alloy へ。`10.96.0.100:5170/5171`、kernel は `KmsgLogConfig`）、`user-namespaces.yaml`（`SysctlConfig` で `user.max_user_namespaces: "11255"`。`hostUsers: false` の Pod が「no space left on device」で作れない件の対処。[Wiki](../.claude/wiki/patterns/talos-user-namespaces-sysctl.md)）。
- 変更したら 2.2 の手順（gen-config → `--dry-run` → apply）。この2つの追加は**再起動なし**で反映された。作り直すときも gen-config を通せば入る。



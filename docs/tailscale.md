# Tailscale で家の外から使う（M6 の準備）

> 状態: **準備だけ済み。まだ動かしていない**（Tailscale の管理画面で OAuth クライアントを作る必要があるため）。
> マニフェストは [kubernetes/optional/tailscale/](../kubernetes/optional/tailscale/)。ここは Flux が見ない場所なので、手順 4 までやるまでクラスタには何も入らない。
> 版: Tailscale Operator の Helm チャート 1.104.7（2026-11-12 公開）。ドキュメントは <https://tailscale.com/docs/kubernetes-operator/install-operator> と同 API サーバーのプロキシの章。

## 何ができるか

- ルーターのポートを開けずに、スマホ・外出先の PC から Grafana・サンプルアプリを開き、`kubectl` を使う。
- 仕組み: クラスタ内の Operator が Tailscale の「ノード」として tailnet に参加し、Ingress ごとにプロキシの Pod（`tag:k8s`）を作る。通信は WireGuard で、外向きの接続だけで成立する。誰がどこへ行けるかは Tailscale 側の ACL（tailnet policy）で決める。
- LAN 内の入口（`*.home.arpa`、Gateway API）はそのまま。Tailscale は別の入口として足す（ホスト名は `grafana.<tailnet 名>.ts.net`）。

## 手順

### 1. Tailscale の管理画面でやること（ユーザーの操作）

1. tailnet を作る（無ければ）。自分のスマホ・PC に Tailscale アプリを入れてログインしておく。
2. **ACL にタグを登録する**（下の「ACL の例」を [Access controls](https://login.tailscale.com/admin/acls) に貼る）。タグが先に無いと OAuth クライアントに付けられない。
3. **HTTPS を有効にする**: DNS のページで MagicDNS を有効にし、「HTTPS Certificates」を有効にする（Ingress の `tls` に必要）。
4. **OAuth クライアントを作る**（Settings → OAuth clients → Generate OAuth client）。
   - スコープ: `Devices Core` の Write と、`Auth Keys` の Write。どちらにもタグ `tag:k8s-operator` を付ける。
   - 出てくる **クライアント ID とシークレット（`tskey-client-...`）はこの画面でしか見えない**。控える。

### 2. 秘密を SOPS で暗号化して置く

`kubernetes/optional/tailscale/operator-oauth.sops.yaml` を作る。平文の Secret の YAML はリポジトリの検査（check-secrets.sh）が止めるので、雛形のファイルは置かず、`kubectl create secret --dry-run` で生成してすぐ暗号化する（`stringData` ではなく `data` になるが、`.sops.yaml` のルールはどちらも暗号化する）。

```powershell
cd kubernetes\optional\tailscale
kubectl create secret generic operator-oauth -n tailscale `
  --from-literal=client_id=<OAuth クライアント ID> `
  --from-literal=client_secret=<tskey-client-...> `
  --dry-run=client -o yaml | Set-Content -Encoding utf8NoBOM operator-oauth.sops.yaml
sops --encrypt --in-place operator-oauth.sops.yaml
# 中身が ENC[...] になっていることを確かめてから（平文のままコミットしない）
git add operator-oauth.sops.yaml
```

`kustomization.yaml` の `# - operator-oauth.sops.yaml` のコメントを外す。（秘密の検査 `scripts/check-secrets.sh` が止めたら、暗号化できているか確かめる。`--no-verify` は使わない。）

### 3. Flux の段を作る

`flux-tailscale.yaml.example` を `kubernetes/clusters/homelab/tailscale.yaml` にコピーして push する。

```powershell
Copy-Item kubernetes\optional\tailscale\flux-tailscale.yaml.example kubernetes\clusters\homelab\tailscale.yaml
bash scripts/validate-manifests.sh   # Flux の path に入るので検査される
git add kubernetes\clusters\homelab\tailscale.yaml; git commit; git push
flux reconcile source git flux-system; flux get ks tailscale; flux get hr -n tailscale
```

確認: `kubectl -n tailscale get pods` で operator が Running。Tailscale の管理画面の Machines に `homelab-operator`（タグ `tag:k8s-operator`）が出る。

### 4. Grafana とサンプルを tailnet に出す

`kustomization.yaml` の `exposure/grafana-ingress.yaml`、`exposure/sample-ingress.yaml` のコメントを外して push する。

- 方式は Ingress（`ingressClassName: tailscale`）。Operator 自体が持つ機能で、確実に動く方法。
- Gateway API（`gatewayClassName: tailscale`）でも出せるかは、Operator の版の対応を公式ドキュメントで確かめてから。このラボは LAN 側が Gateway API なので、揃えたいときの宿題。
- 確認: スマホの Wi-Fi を切り、テザリングにして Tailscale をオンにし、`https://grafana.<tailnet 名>.ts.net` を開く。ルーターのポート開放は 0 のまま。

### 5. kubectl を API サーバーのプロキシ経由にする

`helmrelease.yaml` の `apiServerProxyConfig.mode: "true"`（auth モード）で、Operator が tailnet 上で API サーバーのプロキシを提供する。tailnet のユーザーを Kubernetes のユーザーとして代理（impersonate）するので、権限は ACL の `grants` で決める（下の例）。

```powershell
tailscale configure kubeconfig homelab-operator   # 外出先の PC で。kubeconfig に tailnet 経由のコンテキストが足される
kubectl get nodes
```

- 最初は `system:masters`（cluster-admin）ではなく、読み取りだけのグループ（例 `tailnet-readers`）から始めるのが安全。ClusterRoleBinding で `view` に結び付ける:
  ```yaml
  apiVersion: rbac.authorization.k8s.io/v1
  kind: ClusterRoleBinding
  metadata: {name: tailnet-readers}
  roleRef: {apiGroup: rbac.authorization.k8s.io, kind: ClusterRole, name: view}
  subjects: [{apiGroup: rbac.authorization.k8s.io, kind: Group, name: tailnet-readers}]
  ```
- 管理操作もやるなら、grants の `impersonate.groups` を `system:masters` にした行を足す（自分の端末だけ）。

## ACL の例（自分の端末だけ）

Tailscale の管理画面の Access controls（HuJSON、コメント可）。`you@example.com` は自分のログイン名に置き換える。

```jsonc
{
  // タグを使える人。tag:k8s は Operator（tag:k8s-operator）が作るプロキシ用
  "tagOwners": {
    "tag:k8s-operator": [],
    "tag:k8s": ["tag:k8s-operator"],
  },

  "grants": [
    // 自分の端末だけが、Ingress のプロキシ（tag:k8s）の 443 に届く
    {
      "src": ["you@example.com"],
      "dst": ["tag:k8s"],
      "ip":  ["443"],
    },
    // 自分の端末だけが、API サーバーのプロキシ（tag:k8s-operator）の 443 に届き、読み取りグループとして代理される
    {
      "src": ["you@example.com"],
      "dst": ["tag:k8s-operator"],
      "ip":  ["443"],
      "app": {
        "tailscale.com/cap/kubernetes": [
          {"impersonate": {"groups": ["tailnet-readers"]}},
        ],
      },
    },
  ],

  // 既定の「全員が全員に届く」ルールは入れない（上の grants だけにする）。
  // 変更の前に、画面の Preview rules / tests で自分の端末の通り方を確かめる。
  "tests": [
    {"src": "you@example.com", "accept": ["tag:k8s:443", "tag:k8s-operator:443"]},
  ],
}
```

注意: 画面の既定の ACL には「全員が全員に届く」行がある。置き換えるときに自分が締め出されないよう、`tests` を付けて保存し、Tailscale アプリが入った端末から届くことを確かめる。

## 元に戻す・無効にする

- `kubernetes/clusters/homelab/tailscale.yaml` を消して push（`prune: true` なので Operator とプロキシが消える）。Tailscale の管理画面の Machines から該当ノードを削除し、OAuth クライアントも失効させる。
- 秘密が漏れた疑いがあるときは、先に OAuth クライアントを失効させる。

## 事前の確認（2026-12-01 に実施）

- `kustomize build kubernetes/optional/tailscale` が通る（Namespace・HelmRepository・HelmRelease）。
- `helm template` を HelmRelease の values で通し、Secret 名が `operator-oauth`（キー `client_id` / `client_secret`）、`APISERVER_PROXY=true`、memory 上限が入ることを確認。
- `validate-manifests.sh` は Flux の path だけを見るので、`kubernetes/optional` は手順 3 まで検査されない。

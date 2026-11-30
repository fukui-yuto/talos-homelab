# Cilium

- 版: Cilium 1.20.5（helm chart `cilium/cilium`）、Gateway API の CRD は v1.6.3（standard）
- Kubernetes 1.37 は Cilium 1.20 のテスト範囲（1.33〜1.36）の外。2026-11-30 に Ready・DNS・Service・外向き通信を確認済み。
- 値: `values.yaml`（手順6で Flux の HelmRelease が同じ値で引き継ぐ）

## 初回（手動）のインストール

```powershell
$env:KUBECONFIG = "$HOME\.talos-homelab\kubeconfig"
kubectl apply --server-side -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.6.3/standard-install.yaml
helm repo add cilium https://helm.cilium.io/
helm install cilium cilium/cilium --version 1.20.5 --namespace kube-system -f kubernetes\infrastructure\controllers\cilium\values.yaml
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status --brief   # OK
```

- Gateway API の CRD は Cilium より先に入れる（無いと operator がエラーを出す。後から入れたら cilium と cilium-operator を rollout restart）。
- hubble-ui が一度 `ImagePullBackOff`（quay の digest が not found）になったが、Pod を消して取り直したら動いた。

#!/usr/bin/env bash
# Kubernetes マニフェストの検査: kustomize build → kubeconform（スキーマ検査）。
# 使い方: kustomize と kubeconform を PATH に置いて `bash scripts/validate-manifests.sh`
set -euo pipefail
cd "$(dirname "$0")/.."

# クラスタは 1.37 だが、組み込みスキーマ（yannh/kubernetes-json-schema）がある版で検査する。
K8S_VERSION="${K8S_VERSION:-1.35.0}"
CRD_CATALOG='https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json'

# -skip Secret: *.sops.yaml は sops: キーを持つので strict で落ちる。Secret はこの検査から外す。
# -ignore-missing-schemas: CRD カタログに無い種類だけ通す。
KUBECONFORM=(kubeconform -strict -summary -kubernetes-version "$K8S_VERSION"
  -schema-location default -schema-location "$CRD_CATALOG"
  -ignore-missing-schemas -skip Secret)

fail=0
check() { # $1=説明 $2=コマンド（標準出力のマニフェストを検査）
  echo "=== $1"
  if ! "${@:2}" | "${KUBECONFORM[@]}" -; then fail=1; fi
}

# Flux の Kustomization 群（kustomization.yaml が無いので YAML をそのまま検査）
echo "=== kubernetes/clusters/homelab (Flux Kustomization 群)"
"${KUBECONFORM[@]}" kubernetes/clusters/homelab/*.yaml || fail=1

# Flux の Kustomization の spec.path をすべて拾って検査する（段を足しても、ここは直さなくてよい）
mapfile -t dirs < <(
  { echo kubernetes/clusters/homelab/flux-system
    grep -h '^  path: ' kubernetes/clusters/homelab/*.yaml | sed -e 's/^  path: *//' -e 's#^\./##'
  } | grep -v '^kubernetes/clusters/homelab$' | sort -u)
for d in "${dirs[@]}"; do
  check "$d" kustomize build "$d"
done

exit "$fail"

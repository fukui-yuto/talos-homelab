#!/usr/bin/env bash
# GitHub から取っていた外部のマニフェストを、リポジトリの中（vendor/）に取り込む。
#
# なぜ: Flux の kustomize build がそのつど GitHub へ取りに行くと、取得が止まったときに
# kustomize-controller ごと固まり、下流の段がすべて止まった（2026-12-01）。
# 中に取り込めば、クラスタは GitHub の Git リポジトリ（このリポジトリ）だけを見ればよい。
#
# 版を上げるとき: 下の版を書き換えてこのスクリプトを実行し、vendor/ の差分ごとコミットする。
# Renovate は下の版の行だけを書き換える。CI（validate.yml）がこのスクリプトを実行して
# 差分が出ないかを確かめるので、実行し忘れた PR は CI で落ちる。
#
# 使い方: bash scripts/vendor-remote.sh   （curl と、kustomize か kubectl が要る）
set -euo pipefail
cd "$(dirname "$0")/.."

# renovate: datasource=github-tags depName=rancher/local-path-provisioner
LOCAL_PATH_PROVISIONER_VERSION=v0.0.37
# renovate: datasource=github-tags depName=alex1989hu/kubelet-serving-cert-approver
KUBELET_SERVING_CERT_APPROVER_VERSION=v0.12.1
# renovate: datasource=github-releases depName=kubernetes-sigs/gateway-api
GATEWAY_API_VERSION=v1.7.0

header() {
  printf '# このファイルは scripts/vendor-remote.sh が作る。手で編集しない。\n# 取得元: %s\n' "$1"
}

# kustomize が無ければ kubectl に内蔵の kustomize を使う（Windows の PC には kubectl だけのことがある）。
kbuild() {
  if command -v kustomize >/dev/null 2>&1; then kustomize build "$1"; else kubectl kustomize "$1"; fi
}

# 取得に失敗したとき既存のファイルを壊さないよう、一時ファイルに書いてから置き換える
# （2026-12-01: kustomize が無くて途中で止まり、ヘッダーだけのファイルが残った）。
fetch_curl() { header "$1"; curl -fsSL --retry 3 "$1"; }
fetch_kustomize() { header "$1"; kbuild "$1"; }
write() {
  local dst=$1; shift
  if "$@" > "$dst.tmp"; then mv "$dst.tmp" "$dst"; else rm -f "$dst.tmp"; echo "取得に失敗: $dst" >&2; exit 1; fi
}

lp_dir=kubernetes/infrastructure/controllers/local-path/vendor
lp_src="github.com/rancher/local-path-provisioner/deploy?ref=${LOCAL_PATH_PROVISIONER_VERSION}"
mkdir -p "$lp_dir"
write "$lp_dir/local-path-storage.yaml" fetch_kustomize "$lp_src"

ap_dir=kubernetes/infrastructure/controllers/metrics-server/vendor
ap_src="https://raw.githubusercontent.com/alex1989hu/kubelet-serving-cert-approver/${KUBELET_SERVING_CERT_APPROVER_VERSION}/deploy/standalone-install.yaml"
mkdir -p "$ap_dir"
write "$ap_dir/kubelet-serving-cert-approver.yaml" fetch_curl "$ap_src"

# Gateway API の CRD（standard チャネル）。Cilium の版が求める版に合わせる。
gw_dir=kubernetes/infrastructure/controllers/gateway-api/vendor
gw_src="https://github.com/kubernetes-sigs/gateway-api/releases/download/${GATEWAY_API_VERSION}/standard-install.yaml"
mkdir -p "$gw_dir"
write "$gw_dir/standard-install.yaml" fetch_curl "$gw_src"

echo "取り込みました: $lp_dir/local-path-storage.yaml, $ap_dir/kubelet-serving-cert-approver.yaml, $gw_dir/standard-install.yaml"

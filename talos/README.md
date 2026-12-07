# talos/

Talos の machine config まわり（パッチ、Image Factory のスキーマ、暗号化した秘密）を置く。

## 操作 PC（Windows）のツールと版

winget で版を固定して入れた（2026-11-29）。公開から7日未満の版は避けている。

| ツール | winget ID | 版 | 備考 |
|---|---|---|---|
| talosctl | `Sidero.talosctl` | 1.14.7 | 1.14.7 は公開から7日未満だったため1つ前に固定 |
| kubectl | `Kubernetes.kubectl` | 1.37.2 | talosctl 1.14.6 の既定の Kubernetes は 1.37.1 |
| helm | `Helm.Helm` | 4.3.2 | |
| flux | `FluxCD.Flux` | 2.10.1 | |
| sops | `SecretsOPerationS.SOPS` | 3.13.3 | |
| age | `FiloSottile.age` | 1.3.2 | `age-keygen` も同梱 |
| Rufus | `Rufus.Rufus` | 4.16 | ISO を USB に書く（DD イメージモード） |

入れ直すとき:

```powershell
winget install --id Sidero.talosctl --version 1.14.7 -e
winget install --id Kubernetes.kubectl --version 1.37.2 -e
winget install --id Helm.Helm --version 4.3.2 -e
winget install --id FluxCD.Flux --version 2.10.1 -e
winget install --id SecretsOPerationS.SOPS --version 3.13.3 -e
winget install --id FiloSottile.age --version 1.3.2 -e
```

注意: Docker Desktop を入れていると、その kubectl（古い版）が PATH で先に見つかる。`(Get-Command kubectl -All).Source` で確かめる。

## Talos / Kubernetes の版

| 項目 | 版 |
|---|---|
| Talos | 1.14.6（2026-11-30 にインストール） |
| Kubernetes | 1.37.1（talosctl 1.14.6 の既定） |

## Image Factory

- スキーマ: `schematic.yaml`（拡張: `siderolabs/amd-ucode`、`siderolabs/realtek-firmware`）
- スキーマ ID: `f5e3fda117b518ffc3b0d59f4c3397744019620b524d40bb86fdbaeef738fca5`
- ISO: https://factory.talos.dev/image/f5e3fda117b518ffc3b0d59f4c3397744019620b524d40bb86fdbaeef738fca5/v1.14.6/metal-amd64.iso
- インストーラー: `factory.talos.dev/metal-installer/f5e3fda117b518ffc3b0d59f4c3397744019620b524d40bb86fdbaeef738fca5:v1.14.7`

Secure Boot は BIOS で無効にし、通常の ISO を使う（鍵の登録が要らず、作り直しが楽なため）。

ID を取り直すとき（同じ内容なら同じ ID が返る）:

```powershell
curl.exe -X POST --data-binary "@talos/schematic.yaml" https://factory.talos.dev/schematics
```

## SOPS（age）

- 秘密鍵: `%APPDATA%\sops\age\keys.txt`（リポジトリの外。本人だけが読めるよう権限を絞った）。パスワードマネージャーにも控える。
- 公開鍵とルール: リポジトリ直下の `.sops.yaml`。
- `talos/*.sops.yaml` は値をすべて暗号化、`kubernetes/**/*.sops.yaml` は `data` / `stringData` だけ暗号化する。

```powershell
sops -e -i talos\secrets.sops.yaml   # 暗号化（ファイル名でルールが決まる）
sops -d talos\secrets.sops.yaml      # 復号して表示
```

## 設定の生成と適用

生成物（`controlplane.yaml`・`talosconfig`・`kubeconfig`）はリポジトリの外、`%USERPROFILE%\.talos-homelab\` に置く。

```powershell
.\scripts\gen-config.ps1                       # secrets.sops.yaml を一時的に復号して生成し、validate まで行う
$env:TALOSCONFIG = "$HOME\.talos-homelab\talosconfig"

# 初回（メンテナンスモードのノードへ）
talosctl apply-config --insecure -n 192.168.210.13 -e 192.168.210.13 --file $HOME\.talos-homelab\controlplane.yaml
talosctl bootstrap -n 192.168.210.13           # クラスタで1回だけ
talosctl kubeconfig $HOME\.talos-homelab\kubeconfig -n 192.168.210.13

# 2回目以降（パッチを変えたとき）
talosctl apply-config -n 192.168.210.13 --file $HOME\.talos-homelab\controlplane.yaml
```

パッチは Talos 1.14 の新しい形式（`kind:` 付きのドキュメント）で書く。`.cluster.network` や `.machine.install` などの古い書き方は、1.14 で非推奨になった。

## 電源と状態（scripts/node.ps1）

```powershell
.\scripts\node.ps1 status   # 応答・版・サービス
.\scripts\node.ps1 start    # Wake-on-LAN（BIOS 側の WoL も有効にしておく）
.\scripts\node.ps1 stop     # talosctl shutdown
.\scripts\node.ps1 reboot
```

# talos/

Talos の machine config まわり（パッチ、Image Factory のスキーマ、暗号化した秘密）を置く。

## 操作 PC（Windows）のツールと版

winget で版を固定して入れた（2026-11-29）。公開から7日未満の版は避けている。

| ツール | winget ID | 版 | 備考 |
|---|---|---|---|
| talosctl | `Sidero.talosctl` | 1.14.6 | 1.14.7 は公開から7日未満だったため1つ前に固定 |
| kubectl | `Kubernetes.kubectl` | 1.37.2 | talosctl 1.14.6 の既定の Kubernetes は 1.37.1 |
| helm | `Helm.Helm` | 4.3.2 | |
| flux | `FluxCD.Flux` | 2.10.1 | |
| sops | `SecretsOPerationS.SOPS` | 3.13.3 | |
| age | `FiloSottile.age` | 1.3.2 | `age-keygen` も同梱 |
| Rufus | `Rufus.Rufus` | 4.16 | ISO を USB に書く（DD イメージモード） |

入れ直すとき:

```powershell
winget install --id Sidero.talosctl --version 1.14.6 -e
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
| Talos | 1.14.6（予定。インストール時に確定） |
| Kubernetes | 1.37.1（talosctl 1.14.6 の既定） |

## Image Factory

- スキーマ: `schematic.yaml`（拡張: `siderolabs/amd-ucode`、`siderolabs/realtek-firmware`）
- スキーマ ID: `806aea9f1e36329539432941306303f3e1ccb881975d1d095797bc082e1051c3`
- ISO: https://factory.talos.dev/image/806aea9f1e36329539432941306303f3e1ccb881975d1d095797bc082e1051c3/v1.14.6/metal-amd64.iso
- インストーラー: `factory.talos.dev/metal-installer/806aea9f1e36329539432941306303f3e1ccb881975d1d095797bc082e1051c3:v1.14.6`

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

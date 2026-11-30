# kagent は CPU の 4B モデルでは実用にならない（1 回の質問に 4〜8 分、しかも答えが浅い）ので外した

- 種別: 失敗 / 判断（M8-2）
- 問題: kagent 0.10.7 + Ollama（qwen3:4b-instruct-2507-q4_K_M、E2 の CPU）で、読み取り専用の調査エージェントに「sample 名前空間の Pod の状態を教えて」と聞いたら、答えられるか。
- 結果（A2A の message/send、同じ質問を3回）:

| 質問 | 所要時間 | プロンプトのトークン | ツール呼び出し | 答え |
|---|---|---|---|---|
| 1 回目（日本語が引数で壊れて「sample」だけが届いた） | 503 秒 | 2,171 → 2,322 | namespaces_list | 「Namespace は Active。Pod の詳細は未確認」 |
| 2 回目「sample 名前空間の Pod の状態を教えてください」 | 345 秒 | 2,182 → 2,322 | namespaces_list（Pod の一覧ではない） | 「sample は存在し Active」だけ |
| 3 回目 ツール名まで指定して Pod 一覧を依頼 | 267 秒 | 2,208 → 2,348 | namespaces_list の1回だけ | 「pods_list_in_namespace を呼びます。実行中です」と書いて終了（呼ばずに止まった） |

- 原因:
  - 時間: エージェントはプロンプトだけで約 2,200 トークン（システムプロンプト + kagent の既定の文脈 + ツール定義 7 個）。冷えた状態の読み取りが 15 トークン/秒前後なので、1 回の LLM 呼び出しで 2〜4 分かかる。ツールを呼ぶたびに LLM をもう 1 回呼ぶので、最低 2 回で数分になる。
  - 質: 4B はツールを選び間違え（Pod の一覧のはずが Namespace の一覧）、次のツールを呼ぶ代わりに「呼びます」と文章で終わらせた。
- 仕組み自体は動いた（ここまでは確認済み）: chart 0.10.7 の内蔵 PostgreSQL、RemoteMCPServer で読み取り専用 MCP サーバー（クラスタ内、`read_only = true` と RBAC の二重）、`toolNames` で 7 個に絞ったエージェント、A2A（`/api/a2a/<ns>/<agent>/`）の呼び出し。
- 判断: kagent・内蔵 PostgreSQL・クラスタ内の MCP サーバーは消した（Ollama は残す）。やり直すなら次のどれか:
  - 外部の LLM（API の鍵は SOPS）に向ける。小さな質問なら数秒で済む。
  - 7B 以上のモデル。ただしこの CPU では 3 トークン/秒前後になり、さらに遅い。
  - 「調べる」は Claude Code + 読み取り専用 MCP（M8-1）に任せ、Ollama は別の用途（要約など）に使う。
- 知っておくと良いこと:
  - kagent 1.0.x は外部の PostgreSQL（接続文字列の Secret 2 つ）が必須。0.10.x は評価用の内蔵 PostgreSQL がある。
  - chart に priorityClassName の値が無い。HelmRelease の `postRenderers`（kustomize の patches）で Deployment に付けた。Agent の Pod は CRD に priorityClassName の項目が無く付けられない。
  - Agent の Pod は securityContext を CRD の `declarative.deployment` に書かないと、restricted の名前空間で作れない。
  - 内蔵 PostgreSQL（library/postgres 18.6/18.7-alpine3.23）は Trivy で Critical が 1 件（gosu が持つ Go の stdlib、CVE-2025-68121）出て、公式の最新（18.7）でも消えなかった。
  - Flux の Kustomization が `wait: true` のとき、Pod が作れない（Agent が Ready にならない）と新しい版の適用が止まる。`flux reconcile ks <名前> --with-source` で押し直す。
  - node の fetch は応答ヘッダーを 5 分で打ち切る（undici の既定）。長い LLM 呼び出しは curl の `--max-time` で。
- 根拠: raw/2026-12-01-ai.md

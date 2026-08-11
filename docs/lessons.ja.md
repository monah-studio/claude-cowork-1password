# 1Password 24/7 待機 — 実戦の教訓（日本語）

> 1Password を Claude Cowork / Claude Code に 24/7 の資格情報チャネルとして組み込んだ際の実戦的な罠と動作するレシピ。
> 参考リンク：[docs/references.md](references.md) · ワンクリックプロンプト：[../README.md](../README.md)

---

## 1. 核心結論

| チャネル | 真の24/7？ | デスクトップApp必要？ | 毎回の承認必要？ |
|---|---|---|---|
| **Service Account + `op` CLI** | ✅ | ❌ | ❌ |
| 1Password MCP Server | ❌ | ✅ | ✅ |
| Shell Plugins | ❌ | ✅ | ✅ (Touch ID) |
| Agentic Autofill | ❌ | ✅ | ✅ |

**真の 24/7 チャネルは Service Account + `op` CLI のみです。** 公式の AI エージェント連携（MCP Server / Shell Plugin / Agentic Autofill）はすべて 1Password デスクトップアプリの常駐と毎回の人間による承認を前提としており、アプリを閉じると即座に使えなくなります。

```
┌──────────────────┐        ┌─────────────────────────────┐
│  Claude Cowork   │        │  1Password デスクトップApp   │
│  (Linux サンド)   │  ✗ 通  │  (あなたの Mac)             │
│  op は token のみ│◄──────►│  Touch ID / 承認ダイアログ   │
└──────────────────┘ 信しない└─────────────────────────────┘
        │
        ▼
┌──────────────────────────────────────┐
│ 1Password API  ◄── OP_SERVICE_ACCOUNT_TOKEN  │  ✅ 本当のチャネル
└──────────────────────────────────────┘
```

---

## 2. 実戦の5つの罠

### 罠 1 — 「承認を24時間記憶」は存在しない

- 1Password CLI の App 連携の認可は実際には**10分間の非アクティブで失効**し、**ハードリミットは12時間**。
- **デスクトップアプリをロックすると、承認は即座に全取り消し。**
- **新しいターミナルウィンドウごとに再認可が必要。**
- CLI に「一度承認すれば24時間記憶」という設定は**存在しません**。それはブラウザ拡張の自動入力設定であり、CLI 認証の話ではありません。

**公式ドキュメント**：[1Password CLI app integration security](https://www.1password.dev/cli/app-integration-security) — "Authorization model" セクションを参照。

### 罠 2 — Cowork サンドボックスは Mac のデスクトップアプリを無視する

- Claude Cowork は**隔離された Linux VM** で動作し、その `op` は **Mac の 1Password デスクトップアプリと通信しません**。
- 認証は **`OP_SERVICE_ACCOUNT_TOKEN` のみ**。
- Mac での Touch ID 承認や「記憶」設定は Cowork セッションには**一切影響しません**。
- これが他の Cowork チャットが「トークンがない／動かない」と言い続ける理由です。

```
あなたの Mac:  Touch ID → 1Password App → op (Mac ターミナル)   ✅ ここで有効
Cowork VM:     op ──あなたのAppと疎通なし──→ 1Password API      ❌ token のみ
```

### 罠 3 — `settings.json` の env にホットリロードは無い

- `~/.claude/settings.json` の環境変数は**セッション起動時のみ読み込まれます**。
- ファイルを編集しても**実行中のセッションや開いているチャットには影響しません**。
- トークンを反映するには**新しいセッションを起動する必要があります**。
- 設定しても「動かない」最大の原因がこれです。

### 罠 4 — Service Account を削除すると token は永久に失効する

- コンソールで Service Account を失効・削除すると、発行済みの**全トークンが即座に `403 Forbidden (Service Account Deleted)`** になります。
- **復旧は不可能**です。**新しい Service Account を作成**し、新しい `ops_...` トークンを以下に反映する必要があります：
  - サンドボックスの起動スクリプト
  - `~/.claude/settings.json`（および token を埋め込んだ自己完結スキル）

### 罠 5 — サンドボックスのプロキシ変数で `op` がハングする

- Cowork サンドボックスの不正な `HTTP_PROXY`/`NO_PROXY`（IPv6 エントリ等）で `op` がハングする場合があります。
- `op` を呼ぶ前に除去してください：

```bash
env -u HTTP_PROXY -u HTTPS_PROXY -u http_proxy -u https_proxy \
    -u ALL_PROXY -u all_proxy -u NO_PROXY -u no_proxy op ...
```

---

## 3. 動作するレシピ

### Part A — 一度だけ：Service Account を作成

1. https://start.1password.com → **Developer → Service Accounts** → **Create**。
2. 対象 vault（例 `Claude Code`）のみに付与、権限は**`read_items` のみ**。
3. `ops_...` トークンをコピー（**一度だけ表示**）。

### Part B — Claude Code（macOS）

1. `brew install 1password-cli`
2. `~/.claude/settings.json` にマージ：
   ```json
   { "env": { "OP_SERVICE_ACCOUNT_TOKEN": "ops_..." } }
   ```
3. **全セッションを再起動**（env は起動時のみ読み込み）。

### Part C — Claude Cowork サンドボックス

1. `op` + 起動スクリプトを**永続ワークスペース**に配置（VM は `/tmp` と home をリセット）。
2. 起動スクリプトは：env または `0600` ファイルから token を読み、`op` を見つけ、`op whoami` で自己チェック。
3. 各新セッション：
   ```bash
   . /path/to/1password/op_env.sh
   op read "op://Claude Code/<ITEM_ID>/credential"
   ```

---

## 4. 検証チェックリスト

- [ ] `op whoami` → チームURL + `SERVICE_ACCOUNT`
- [ ] `op vault list` → 対象 vault が表示される
- [ ] `op read "op://<VAULT>/<ITEM_ID>/credential"` が値を返す
- [ ] `settings.json` 編集後に**全新セッション**が token を拾う
- [ ] エージェントが自分で `op read` で key を取得できる（手貼り不要）
- [ ] コミットしたファイルに実際の token / 項目ID / アカウント情報が無い

---

## 5. セキュリティ

- token は**読み取り専用の vault キー**です。コミットしない、チャットに貼らない、エージェントの記憶に書き込まない。
- **最小権限**：読み取り専用 + エージェントが必要な vault のみ。
- **ローテーション**：コンソール → Developer → Service Accounts → 旧 SA を失効 → 新規作成 → 全箇所を更新。
- **自己完結スキル**：token をスキルに埋め込んで全チャットで使えるようにする場合、スキルの共有・漏洩＝token 漏洩であることを理解する。

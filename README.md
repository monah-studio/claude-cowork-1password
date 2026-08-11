# 1Password 24/7 Standby for Claude Cowork & Claude Code

> **Connect 1Password to your AI agents so they can fetch credentials on demand — 24/7, no desktop app, no human pasting keys.**
> **把 1Password 接入你的 AI agents，让它们随时自取凭据——24/7、免桌面 App、免人工贴 key。**
> **1Password を AI エージェントに接続し、オンデマンドで資格情報を取得 — 24/7・デスクトップアプリ不要・手動貼り付け不要。**
> **1Password를 AI 에이전트에 연결하여 필요할 때 자격 증명을 자동으로 가져오기 — 24/7, 데스크톱 앱 불필요, 수동 입력 불필요.**

---

## 🚀 Quick Start — One-Click Agent Prompt / 一键复制 Prompt / ワンクリックプロンプト / 원클릭 프롬프트

> **Copy the entire block below and paste it to any AI agent. It will set up the whole thing for you.**
> **复制下面整个代码块，粘贴给任意 AI agent，它会帮你完成整套设定。**
> **下のブロックをすべてコピーして任意の AI エージェントに貼り付けると、セットアップ全体を実行してくれます。**
> **아래 전체 블록을 복사하여 어떤 AI 에이전트에 붙여넣으면 전체 설정을 자동으로 완료합니다.**

````text
YOU ARE SETTING UP 1PASSWORD AS A 24/7 CREDENTIAL CHANNEL FOR AI AGENTS.
Follow EXACTLY. Do not invent settings.

== CONTEXT ==
- ONLY true 24/7 channel = Service Account + op CLI (OP_SERVICE_ACCOUNT_TOKEN).
- MCP Server, Shell Plugin, Agentic Autofill ALL need the 1Password desktop app + human approval. NOT 24/7.
- Claude Cowork runs in an isolated Linux VM. Its `op` NEVER talks to the Mac desktop app.
  It authenticates ONLY via OP_SERVICE_ACCOUNT_TOKEN. Touch ID on the Mac has ZERO effect on Cowork.

== STEP 1 — GET A VALID TOKEN ==
1. Ask the user to create a Service Account:
   https://start.1password.com → Developer → Service Accounts → Create
   - Name: claude-standby
   - Vault: ONLY the target vault (e.g. "Claude Code"), permission read_items ONLY.
   - Copy the ops_... token (shown ONCE).
2. VERIFY the token BEFORE writing any config:
   OP_SERVICE_ACCOUNT_TOKEN="ops_..." op whoami
   Expect: team URL + "User Type: SERVICE_ACCOUNT".
   If you see "403 Forbidden (Service Account Deleted)" → SA was deleted → create a new one. STOP.

== STEP 2 — CLAUDE CODE (macOS) ==
1. brew install 1password-cli
2. Merge into ~/.claude/settings.json:
   { "env": { "OP_SERVICE_ACCOUNT_TOKEN": "ops_..." } }
3. env vars load ONLY at session launch. Tell the user: CLOSE ALL sessions, start a BRAND-NEW one.

== STEP 3 — CLAUDE COWORK SANDBOX ==
1. Keep op + a bootstrap script in the PERSISTENT workspace (VM resets /tmp & home).
2. Bootstrap must: read token from env or a 0600 file, locate op, self-check via op whoami.
3. Each session:  . /path/to/1password/op_env.sh   then   op read "op://<VAULT>/<ITEM_ID>/credential"

== STEP 4 — SECURITY BY DEFAULT ==
- Never write the real token into memory, chat, or any repo.
- If the SA is revoked/deleted, ALL its tokens die permanently (403). Rotate = create NEW SA,
  update BOTH the sandbox bootstrap and ~/.claude/settings.json.
- If op hangs in a sandbox, strip proxy vars:
  env -u HTTP_PROXY -u HTTPS_PROXY -u http_proxy -u https_proxy -u ALL_PROXY -u all_proxy -u NO_PROXY -u no_proxy op ...

== STEP 5 — VERIFY END-TO-END ==
1. op whoami → SERVICE_ACCOUNT
2. op vault list → target vault present
3. op read "op://<VAULT>/<ITEM_ID>/credential" → returns a value
4. In a BRAND-NEW session, confirm the agent can fetch a key by itself via op read (no human paste).

Report back: which step failed (if any), the exact error text, and final verification results.
````

---

## 🧭 Why This Exists / 为什么需要它 / なぜ必要なのか / 왜 필요한가

AI agents (Claude Cowork, Claude Code, scheduled tasks) constantly need API keys, tokens, SSH keys. Pasting them by hand is slow and leaks them into chat logs. The standard solution is 1Password — but most "AI integrations" stop working when the 1Password desktop app closes.

**This repo is the field-tested recipe for a channel that works unattended.**

| | Service Account + op CLI | MCP Server / Shell Plugin / Agentic Autofill |
|---|---|---|
| Desktop app open? | ❌ No | ✅ Yes |
| Human approval each time? | ❌ No | ✅ Yes |
| True 24/7 unattended? | ✅ **Yes** | ❌ No |
| Touch ID required? | ❌ No | ✅ Yes |

---

## 📁 Docs / 文档 / ドキュメント / 문서

| 语言 Language | Lessons 经验 | Reference 参考 |
|---|---|---|
| 🇨🇳 中文 | [docs/lessons.zh.md](docs/lessons.zh.md) | [docs/references.md](docs/references.md) |
| 🇬🇧 English | [docs/lessons.en.md](docs/lessons.en.md) | [docs/references.md](docs/references.md) |
| 🇯🇵 日本語 | [docs/lessons.ja.md](docs/lessons.ja.md) | [docs/references.md](docs/references.md) |
| 🇰🇷 한국어 | [docs/lessons.ko.md](docs/lessons.ko.md) | [docs/references.md](docs/references.md) |

## 📦 Examples / 示例 / 例 / 예제

- [examples/op_env.sh](examples/op_env.sh) — Cowork sandbox bootstrap template (no secrets)
- [examples/claude-settings.example.json](examples/claude-settings.example.json) — Claude Code settings template (placeholder token)
- [examples/mcp-example.json](examples/mcp-example.json) — Optional 1Password MCP server config

---

## 🔒 Security / 安全 / セキュリティ / 보안

- The Service Account token is a **read-only vault key**. Treat it like a password.
- This repo contains **no real credentials** — everything is `<PLACEHOLDER>`.
- If the SA is deleted, all its tokens die permanently (403). Rotate by creating a new SA.
- ⚠️ Never commit `~/.claude/settings.json` or any file containing a real `ops_...` token.

## ⚖️ License / 许可 / ライセンス / 라이선스

[MIT](LICENSE) © 2026 monah-studio

---

*Built from real production troubleshooting (2026-08). See [lessons](docs/) for the pitfalls — including why "remember approval for 24h" does not exist, and why Cowork sandboxes ignore your Mac's Touch ID.*

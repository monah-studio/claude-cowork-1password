# One-Click Agent Prompt / 一键复制给 Agent 的 Prompt / エージェント用ワンクリックプロンプト / 에이전트용 원클릭 프롬프트

> Copy everything below this line and paste it to any AI agent to have it reproduce the 1Password 24/7 setup step-by-step.
> 复制下面整段内容粘贴给任意 AI agent，让它按步骤复现 1Password 24/7 设定。
> 下の行からすべてコピーして任意の AI エージェントに貼り付けると、1Password 24/7 セットアップを手順どおり再現できます。
> 아래 줄부터 전체를 복사하여 어떤 AI 에이전트에 붙여넣으면 1Password 24/7 설정을 단계별로 재현합니다.

---

```
You are setting up a 24/7 credential channel from 1Password to Claude Cowork AND Claude Code.
Follow this EXACT procedure. Do not skip steps. Do not invent settings that don't exist.

CONTEXT
- The ONLY true 24/7 channel is Service Account + op CLI (OP_SERVICE_ACCOUNT_TOKEN).
- MCP Server, Shell Plugin, Agentic Autofill all need the 1Password desktop app running + human approval. NOT 24/7.
- Claude Cowork runs in an isolated Linux VM. Its `op` NEVER talks to the Mac desktop app.
  It authenticates ONLY via OP_SERVICE_ACCOUNT_TOKEN. Touch ID approval on the Mac has ZERO effect on Cowork.

STEP 1 — Get a valid token
1. Ask the user to create a Service Account in the 1Password web console:
   - https://start.1password.com → Developer → Service Accounts → Create
   - Name: claude-standby
   - Grant access ONLY to the target vault (e.g. "Claude Code") with read_items ONLY.
   - Copy the ops_... token (shown once).
2. VERIFY the token before doing anything else:
   OP_SERVICE_ACCOUNT_TOKEN="ops_..." op whoami
   Expect: your team URL + "User Type: SERVICE_ACCOUNT".
   If you see "403 Forbidden (Service Account Deleted)" the SA was deleted — create a new one.
   Do NOT proceed with a broken token.

STEP 2 — Claude Code (macOS)
1. Ensure op CLI: brew install 1password-cli
2. Write/merge into ~/.claude/settings.json:
   { "env": { "OP_SERVICE_ACCOUNT_TOKEN": "ops_..." } }
3. IMPORTANT: env vars from settings.json load ONLY at session launch. Tell the user to
   CLOSE ALL sessions and start a BRAND-NEW one. There is no hot reload.

STEP 3 — Claude Cowork sandbox
1. Keep op + a bootstrap script in the PERSISTENT workspace (VM resets /tmp & home).
2. op_env.sh must: read token from env or a 0600 file, locate op, self-check via op whoami.
3. In each new session:  . /path/to/1password/op_env.sh   then  op read "op://<VAULT>/<ITEM_ID>/credential"

STEP 4 — Secure by default
- Never write the real token into memory, chat, or any repo.
- If the SA is revoked/deleted, ALL its tokens die permanently (403). Rotate by creating a NEW SA
  and updating BOTH the sandbox bootstrap and ~/.claude/settings.json.
- If op hangs in a sandbox, strip proxy vars first:
  env -u HTTP_PROXY -u HTTPS_PROXY -u http_proxy -u https_proxy -u ALL_PROXY -u all_proxy -u NO_PROXY -u no_proxy op ...

STEP 5 — Verify end-to-end
1. op whoami → SERVICE_ACCOUNT
2. op vault list → target vault present
3. op read "op://<VAULT>/<ITEM_ID>/credential" → returns a value
4. In a BRAND-NEW session (after settings.json edit), confirm the agent can fetch the GitHub token
   by itself via op read — no human paste.

Report back: which step failed (if any), the exact error text, and the final verification results.
```

---

## Usage Notes / 使用说明 / 使い方 / 사용법

- Replace `<VAULT>` and `<ITEM_ID>` with the real values for your setup (get IDs via `op item list --vault "<VAULT>"`).
- The prompt is deliberately strict: it rejects fictional settings (e.g. "remember approval 24h") and demands token verification BEFORE any config write.
- Keep the token OUT of this prompt — it is meant to be pasted to agents and may be logged.

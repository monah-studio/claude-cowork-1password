# 1Password 24/7 Standby — Lessons Learned (EN)

> Field-tested pitfalls and the working recipe from wiring 1Password into Claude Cowork & Claude Code as an always-on credential channel.
> Full references: [docs/references.md](references.md) · One-click prompt: [../README.md](../README.md)

---

## 1. Core Conclusion

| Channel | True 24/7? | Needs desktop app? | Human each time? |
|---|---|---|---|
| **Service Account + `op` CLI** | ✅ | ❌ | ❌ |
| 1Password MCP Server | ❌ | ✅ | ✅ |
| Shell Plugins | ❌ | ✅ | ✅ (Touch ID) |
| Agentic Autofill | ❌ | ✅ | ✅ |

**Only Service Account + `op` CLI is a true 24/7 channel.** The official "AI agent" integrations (MCP Server, Shell Plugin, Agentic Autofill) all depend on the 1Password desktop app running and on a human approving each action. Close the app → channel dies.

```
┌──────────────────┐        ┌─────────────────────────────┐
│  Claude Cowork   │        │  1Password Desktop App      │
│  (Linux sandbox) │  ✗ NO  │  (your Mac)                 │
│  op reads token  │◄──────►│  Touch ID / approval        │
└──────────────────┘  never  └─────────────────────────────┘
        │ talks to the app
        ▼
┌──────────────────────────────────────┐
│ 1Password API  ◄── OP_SERVICE_ACCOUNT_TOKEN  │  ✅ the real channel
└──────────────────────────────────────┘
```

---

## 2. The Five Real-World Traps

### Trap 1 — "Remember approval for 24 hours" does NOT exist

- 1Password CLI app-integration authorization actually expires after **10 minutes of inactivity**, with a **hard cap of 12 hours**.
- It is **revoked immediately when the desktop app locks**.
- **Every new terminal window requires re-authorization.**
- There is no "approve once, remember 24h" setting for CLI. That setting belongs to the browser-extension autofill, not CLI auth.

**Official docs:** [1Password CLI app integration security](https://www.1password.dev/cli/app-integration-security) — read the "Authorization model" section.

### Trap 2 — The Cowork sandbox ignores your Mac's desktop app

- Claude Cowork runs in an **isolated Linux VM**. Its `op` binary **never talks to your Mac's 1Password desktop app**.
- It authenticates **only** via `OP_SERVICE_ACCOUNT_TOKEN`.
- So Touch ID approval and any "remember" settings on your Mac have **ZERO effect** on Cowork sessions.
- This is exactly why other Cowork chats keep saying "no token / doesn't work."

```
Your Mac:    Touch ID → 1Password app → op (Mac terminal)     ✅ works here
Cowork VM:   op ──no channel to your app──→  1Password API     ❌ only via token
```

### Trap 3 — `settings.json` env has NO hot reload

- Environment variables from `~/.claude/settings.json` are read **only at session launch**.
- Editing the file does **not** affect running sessions or already-open chats.
- You **MUST start a brand-new session** to pick up the token.
- This is the #1 reason "it still doesn't work" after configuring.

### Trap 4 — Deleting the Service Account kills the token forever

- If you revoke/delete a Service Account in the console, **every token issued to it immediately returns `403 Forbidden (Service Account Deleted)`**.
- There is **no recovery**. You must **create a NEW Service Account** and update the new `ops_...` token in:
  - the sandbox bootstrap script, and
  - `~/.claude/settings.json` (and any self-contained skill that embeds it).

### Trap 5 — Sandbox proxy vars hang `op`

- Malformed `HTTP_PROXY`/`NO_PROXY` (e.g. IPv6 entries) in the Cowork sandbox can make `op` hang.
- Strip them before invoking `op`:

```bash
env -u HTTP_PROXY -u HTTPS_PROXY -u http_proxy -u https_proxy \
    -u ALL_PROXY -u all_proxy -u NO_PROXY -u no_proxy op ...
```

---

## 3. Working Recipe

### Part A — One-time: create the Service Account

1. https://start.1password.com → **Developer → Service Accounts** → **Create**.
2. Grant access **only** to the target vault (e.g. `Claude Code`), permission **`read_items` only**.
3. Copy the `ops_...` token (**shown once**).

### Part B — Claude Code (macOS)

1. `brew install 1password-cli`
2. Merge into `~/.claude/settings.json`:
   ```json
   { "env": { "OP_SERVICE_ACCOUNT_TOKEN": "ops_..." } }
   ```
3. **Restart all sessions** (env loads only at launch).

### Part C — Claude Cowork sandbox

1. Keep `op` + a bootstrap script in the **persistent workspace** (the VM resets `/tmp` and home).
2. The bootstrap script must: read the token from env or a `0600` file, locate `op`, self-check via `op whoami`.
3. In each new session:
   ```bash
   . /path/to/1password/op_env.sh
   op read "op://Claude Code/<ITEM_ID>/credential"
   ```

---

## 4. Verification Checklist

- [ ] `op whoami` → your team URL + `SERVICE_ACCOUNT`
- [ ] `op vault list` → shows the target vault
- [ ] `op read "op://<VAULT>/<ITEM_ID>/credential"` returns a value
- [ ] After editing `settings.json`, a **brand-new** session picks up the token
- [ ] The agent can fetch a key by itself via `op read` (no human paste)
- [ ] No real token / item ID / account string in any committed file

---

## 5. Security

- The token is a **read-only vault key**. Never commit it, never paste it in chat, never write it into agent memory.
- **Least privilege:** read-only on the one vault the agents need.
- **Rotation:** console → Developer → Service Accounts → revoke the old SA, create a new one, update all locations.
- **Self-contained skills:** if you embed the token inside a skill so every chat can use it, understand that sharing/leaking the skill leaks the token.

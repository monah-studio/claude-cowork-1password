# 1Password 24/7 Standby for Claude Cowork & Claude Code

Connect your 1Password vault to both **Claude Cowork** (the desktop app's sandboxed agent environment) and **Claude Code** (the terminal CLI), so any session can fetch credentials on demand — without a human pasting keys and without the 1Password desktop app needing to stay open.

This guide is **safe to share**: it contains no real tokens, item IDs, or account details. Every sensitive value appears as a `<PLACEHOLDER>`.

---

## Table of Contents

- [Why this works](#why-this-works)
- [Architecture: which channel is really 24/7](#architecture-which-channel-is-really-247)
- [Prerequisites](#prerequisites)
- [Part A — Create a Service Account (one-time, in your browser)](#part-a--create-a-service-account-one-time-in-your-browser)
- [Part B — Claude Code (macOS terminal)](#part-b--claude-code-macos-terminal)
- [Part C — Claude Cowork (desktop app sandbox)](#part-c--claude-cowork-desktop-app-sandbox)
- [Part D — Optional: 1Password MCP Server for Environments](#part-d--optional-1password-mcp-server-for-environments)
- [Part E — Optional: Fingerprint (Touch ID) authorization](#part-e--optional-fingerprint-touch-id-authorization)
- [Usage](#usage)
- [Security](#security)
- [Troubleshooting](#troubleshooting)

---

## Why this works

The 1Password **Service Account** is a long-lived token that authenticates directly against the 1Password API. The official `op` CLI (1Password CLI) uses it to read vault items with `op read`, no desktop app required. Because the token is just an environment variable (`OP_SERVICE_ACCOUNT_TOKEN`), it can be injected into any agent runtime — sandbox, terminal, CI, scheduled tasks — and the agent can fetch secrets itself whenever it needs them.

The result: your agents never ask you for keys, and no plaintext secrets are stored in config files, shell profiles, or the agent's memory.

---

## Architecture: which channel is really 24/7

1Password offers several ways to connect to AI agents. Only one is truly always-on:

| Channel | Needs desktop app open? | Human approval each use? | Verdict |
|---|---|---|---|
| **Service Account + `op` CLI** | ❌ No | ❌ No | ✅ **True 24/7** |
| 1Password MCP Server (`1password-mcp`) | ✅ Yes | ✅ Yes (prompt) | Not 24/7 |
| Shell Plugins (`op plugin init claude`) | ✅ Yes | ✅ Yes (Touch ID) | Not 24/7 |
| Agentic Autofill | ✅ Yes | ✅ Yes (prompt) | Not 24/7 |

- **1Password MCP Server** manages *Environments* (a 1Password feature that stores environment variables). It is designed so the agent never sees the secret *values* — only variable names — and the desktop app prompts you to authorize every action.
- **Shell Plugins** let you launch CLIs (including `claude`) with API keys injected via Touch ID.
- **Agentic Autofill** (early access) lets a browser-based agent log in to websites via an end-to-end encrypted channel, with an approval prompt each time.

All three are excellent for *interactive* use, but they all stop working the moment the 1Password desktop app closes or locks. Only the Service Account + `op` CLI path keeps working unattended — which is what "24/7 standby" means.

This guide therefore wires the **Service Account + `op` CLI** path into both Claude Cowork and Claude Code. (The MCP Server setup is included as an optional extra.)

---

## Prerequisites

- A 1Password account (any plan; the guide uses a personal/family account).
- Ability to create a **Service Account** in the 1Password web dashboard.
- **macOS** for the Claude Code part (and the desktop app).
- `git` and a GitHub account (to host this guide / scripts).
- Basic comfort with a terminal.

---

## Part A — Create a Service Account (one-time, in your browser)

1. Sign in to your 1Password account at `https://start.1password.com`.
2. Go to **Developer → Service Accounts** (or use the direct link under *Developer → Directory → Other → Infrastructure Secrets Management → Create a Service Account*).
3. Give it a name, e.g. `claude-ai-standby`.
4. **Least privilege:** grant access only to the vault you want agents to read (e.g. `Claude Code`), and give it **read-only** permission (`read_items` only — not `write_items`, not `share_items`, not `can-create-vaults`).
5. Create it. The wizard shows the token **exactly once** — copy it now, and save it back into 1Password itself if prompted.

> ⚠️ The service account token looks like `ops_...` and is equivalent to a read-only key to your vault. Treat it like a password.

Keep the token for Parts B and C. From now on, all examples refer to it as `<SERVICE_ACCOUNT_TOKEN>`.

---

## Part B — Claude Code (macOS terminal)

Claude Code runs on your Mac, so we inject the token through Claude Code's own settings file. Every session Claude Code starts will inherit it.

### B1. Install the 1Password CLI

```bash
brew install 1password-cli
op --version        # should print e.g. 2.30.0
```

### B2. Add the token to Claude Code's global settings

Edit `~/.claude/settings.json` (create it if it doesn't exist) so it contains:

```json
{
  "env": {
    "OP_SERVICE_ACCOUNT_TOKEN": "<SERVICE_ACCOUNT_TOKEN>"
  }
}
```

That's it. **Restart Claude Code** (new sessions pick up env vars from settings at launch; there is no hot reload).

### B3. Verify inside a Claude Code session

In any Claude Code session, ask Claude to run (or run yourself in a terminal that inherits the token):

```bash
op whoami
```

Expected output includes your account URL (e.g. `https://<your-team>.1password.com`) and `User Type: SERVICE_ACCOUNT`.

> Tip: if `op` isn't on Claude Code's `PATH`, put the full path in the settings env, e.g. `"PATH": "/opt/homebrew/bin:/usr/local/bin:$PATH"`, or reference the absolute `op` path in scripts.

---

## Part C — Claude Cowork (desktop app sandbox)

Claude Cowork runs in a lightweight Linux VM whose filesystem resets between sessions. The persisted workspace folder is the right place to keep a bootstrap script that each session sources to restore the 1Password channel.

### C1. Keep `op` + a bootstrap script in your workspace

Place these in your persisted workspace (e.g. `<workspace>/1password/`):

- `op` — the 1Password CLI binary for the sandbox's architecture.
- `op_env.sh` — a bootstrap script (see below).

`op_env.sh` exports the token from an environment variable *you* provide at source time, or reads it from a local file you keep outside the repo. **Never hard-code the token into the script if the file will be shared.**

Template `op_env.sh`:

```bash
#!/bin/sh
# Bootstrap the 1Password channel for a Cowork sandbox session.
# Usage:  . ./op_env.sh
# Provide the token via the OP_SERVICE_ACCOUNT_TOKEN env var,
# or set OP_TOKEN_FILE to a 0600 file containing the token.

if [ -z "${OP_SERVICE_ACCOUNT_TOKEN}" ] && [ -n "${OP_TOKEN_FILE}" ]; then
  export OP_SERVICE_ACCOUNT_TOKEN="$(cat "${OP_TOKEN_FILE}")"
fi

# Locate the op binary: prefer a persistent copy, fall back to PATH.
if ! command -v op >/dev/null 2>&1; then
  for d in \
    "${OP_BIN_DIR:?set OP_BIN_DIR to the folder containing op}" \
    "$PWD/1password/opbin" \
    "$HOME/1password/opbin"; do
    if [ -x "$d/op" ]; then
      export PATH="$d:$PATH"
      break
    fi
  done
fi

# Optional self-check.
if command -v op >/dev/null 2>&1; then
  echo "op: $(op --version 2>/dev/null)"
  op whoami >/dev/null 2>&1 \
    && echo "1Password channel: ONLINE" \
    || echo "1Password channel: token set but auth failed"
else
  echo "op CLI not found"
fi
```

> **Why the indirection:** the token should live in an environment variable or a 0600 file *outside* any shared repo, so the script itself contains no secrets and can be safely committed.

### C2. Source it in every session, then read secrets

```bash
. /path/to/1password/op_env.sh
op read "op://<VAULT_NAME>/<ITEM_ID>/credential"
```

Example (uses placeholders — replace with your real vault name and item IDs):

```bash
op read "op://Claude Code/<ITEM_ID>/credential"    # e.g. an API key
op read "op://Claude Code/<ITEM_ID>/private_key"   # e.g. an SSH private key
```

To find item IDs:

```bash
op item list --vault "<VAULT_NAME>"
```

---

## Part D — Optional: 1Password MCP Server for Environments

If you also want Claude Code to manage **1Password Environments** (a first-class way to store and inject project secrets without them ever appearing in `mcp.json` or repo files), you can add the official MCP server.

> This is **not** 24/7 — it requires the 1Password desktop app open and you approve each action. It complements the Service Account path for interactive use.

### D1. Turn on the MCP server in the desktop app

1. Open 1Password → **Settings → Labs** → **MCP Server** → enable **Local MCP server**.
2. Go to **Settings → Developer** → select **Integrate with MCP clients**.

### D2. Add it to a Claude Code project

In your project's `.mcp.json`:

```json
{
  "mcpServers": {
    "1password": {
      "command": "1password-mcp"
    }
  }
}
```

If Claude Code's GUI environment can't find the command, use the full path: `"/opt/homebrew/bin/1password-mcp"` or `"/usr/local/bin/1password-mcp"`.

### D3. Use it

Ask Claude Code things like:

- "List my 1Password Environments"
- "Show me the variable names in my project environment"
- "Add a variable for my OpenAI API key"

The agent sees variable **names** only; secret values are injected at runtime by `op`, never returned to the agent.

---

## Part E — Optional: Fingerprint (Touch ID) authorization

> **Short answer to "can other chats just ask me to tap my fingerprint to authorize?"**

- **On your Mac, in Claude Code (terminal): yes.** 1Password Shell Plugins let you unlock credentials with Touch ID / Apple Watch / system auth, and the shell plugin injects the API key into the CLI. This is the classic "fingerprint to authorize" flow.
- **In Claude Cowork sandbox (Linux VM): no.** The sandbox is a remote Linux VM with no access to your Mac's Touch ID or the desktop app's biometric unlock. There is no fingerprint sensor to prompt. That's exactly why the Service Account token is the workable channel there.

### E1. For Claude Code on macOS — Shell Plugin

1. Make sure the 1Password desktop app is installed, signed in, and unlocked.
2. Install the CLI (if not already): `brew install 1password-cli` (2.34.0+ recommended for the Claude Code plugin).
3. Sign in with the desktop app integration:
   ```bash
   op signin
   ```
4. Initialize the Claude Code shell plugin:
   ```bash
   op plugin init claude
   ```
   Follow the prompts: import your `ANTHROPIC_API_KEY` (or select an existing 1Password item), then choose when to use it (recommended: "Use as global default on my system").
5. Source the plugins file so the alias is active, and persist it in your shell RC:
   ```bash
   echo "source ~/.config/op/plugins.sh" >> ~/.zshrc && source ~/.zshrc
   ```
6. Next time you run `claude`, you'll be prompted to unlock with Touch ID / system auth; the `ANTHROPIC_API_KEY` is injected from 1Password — never stored in plaintext.

To inspect or clear the plugin config:
```bash
op plugin inspect claude
op plugin clear claude --all
```

### E2. Why this does not apply to Cowork sandboxes

Claude Cowork runs in an isolated Linux VM on your computer. It cannot reach the 1Password desktop app or your Mac's biometric hardware, so there is no fingerprint prompt available there. Sessions in Cowork get credentials through the Service Account token (Part C), which needs no biometrics and no app — that's what makes it 24/7.

If you want **manual per-use approval** from a Cowork chat, the honest options are:
- Keep the desktop-app-dependent **MCP Server** (Part D) and approve each prompt on the Mac, or
- Have the chat read secrets via the Service Account token but **ask you for a human go/no-go confirmation before each sensitive read** (simple, and gives you the control you may be after without any biometric requirement).

---

## Usage

The following commands work in any session that has the channel bootstrapped (Part B for Claude Code, Part C for Cowork):

```bash
op whoami                                   # confirm account + SERVICE_ACCOUNT
op vault list                               # list accessible vaults
op item list --vault "<VAULT_NAME>"         # list items in a vault
op item get "<ITEM_ID>" --vault "<VAULT_NAME>"   # inspect an item
op read "op://<VAULT_NAME>/<ITEM_ID>/credential" # read a secret value
```

### Loading secrets into a process (instead of pasting values)

```bash
export MY_KEY="op://<VAULT_NAME>/<ITEM_ID>/credential"
op run -- printenv MY_KEY        # value injected only at runtime
```

### Secret references in config files

You can put `op://...` references directly in `.env` / config files and resolve them with `op run --env-file ./node.env -- <cmd>` or `op inject --in-file config.yml.tpl --out-file config.yml`. The plaintext secret never sits on disk.

---

## Security

- **The token is a vault read key.** Keep it in an environment variable or a `0600` file; never commit it, never paste it in chat, never write it into agent memory.
- **Least privilege.** Give the Service Account read-only access to only the vault(s) agents need.
- **Rotation.** If you suspect exposure: 1Password dashboard → Developer → Service Accounts → revoke the token, create a new one, update `~/.claude/settings.json` and your sandbox bootstrap.
- **Proxy gotcha.** In some sandboxes, `op` can hang on malformed `HTTP_PROXY`/`NO_PROXY` values. Clear them before invoking `op`:
  ```bash
  env -u HTTP_PROXY -u HTTPS_PROXY -u http_proxy -u https_proxy \
      -u ALL_PROXY -u all_proxy -u NO_PROXY -u no_proxy op whoami
  ```
- **Sandbox filesystem resets.** The Cowork VM's `/tmp` and home are ephemeral. Persist the bootstrap under the *workspace* folder, and keep the token in your host environment (settings.json / shell profile), not in the VM.

---

## Troubleshooting

### "No accounts configured" / `op whoami` fails

The session does **not** have `OP_SERVICE_ACCOUNT_TOKEN` set. Causes and fixes:

- Claude Code: you edited `~/.claude/settings.json` but didn't start a **new** session. Env vars are read at launch; restart Claude Code.
- Cowork: the token is injected per-session. Run `. /path/to/1password/op_env.sh` (or have your agent do it) before using `op`.
- Other Cowork chats / scheduled tasks won't see it automatically until the host environment provides the token to every new session.

### `op item list` requires a vault

Service-account sessions must specify the vault:

```bash
op item list --vault "<VAULT_NAME>"
op item get "<ITEM_ID>" --vault "<VAULT_NAME>"
```

### `op read` fails on titles with spaces / parentheses

Use the **item ID**, not the title, in secret references:

```bash
op read "op://<VAULT_NAME>/<ITEM_ID>/credential"   # works
# op read "op://<VAULT_NAME>/My Key (x)/credential"  # may fail to parse
```

### Proxy hangs

Clear the proxy env vars as shown in [Security](#security).

### MCP server not found in a GUI-launched host

GUI apps may not inherit your shell `PATH`. Use the absolute path to `1password-mcp` (or `op`) in the config.

---

## What this repo contains

| Path | Purpose |
|---|---|
| `README.md` | This guide |
| `examples/op_env.sh` | Token-less bootstrap template for Cowork sandboxes |
| `examples/claude-settings.example.json` | Settings template for Claude Code (placeholder token) |
| `examples/mcp-example.json` | Optional 1Password MCP server config |

All files use placeholders — there are **no real credentials** in this repository.

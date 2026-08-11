# 1Password 24/7 Standby — Lessons Learned / 实战经验 / 実戦の教訓 / 실전 교훈

> This document captures the real-world lessons from wiring 1Password into Claude Cowork & Claude Code as an always-on (24/7) credential channel.
> 本文记录将 1Password 接入 Claude Cowork / Claude Code 实现 24/7 待命通道的真实经验与踩坑。
> このドキュメントは、1Password を Claude Cowork / Claude Code に常時稼働（24/7）の認証情報チャネルとして組み込んだ際の実戦的な教訓をまとめたものです。
> 이 문서는 1Password를 Claude Cowork / Claude Code에 24/7 상시 대기 자격증명 채널로 연결하면서 얻은 실제 경험과 교훈을 기록합니다.

---

## 1. Core Conclusion / 核心结论 / 核心結論 / 핵심 결론

| Channel / 通道 / チャネル / 채널 | True 24/7? | Needs desktop app? | Needs human each time? |
|---|---|---|---|
| **Service Account + `op` CLI** | ✅ Yes | ❌ No | ❌ No |
| 1Password MCP Server (`1password-mcp`) | ❌ | ✅ | ✅ |
| Shell Plugins (`op plugin init claude`) | ❌ | ✅ | ✅ (Touch ID) |
| Agentic Autofill | ❌ | ✅ | ✅ |

**EN:** Only the Service Account + `op` CLI path is a true 24/7 channel. All official "AI agent" integrations (MCP Server, Shell Plugin, Agentic Autofill) depend on the 1Password desktop app running and on a human approving each action. The moment the app closes or locks, those channels die.

**中:** 只有 Service Account + `op` CLI 是真正的 24/7 通道。官方所有"AI agent 集成"（MCP Server、Shell Plugin、Agentic Autofill）都依赖 1Password 桌面 App 常开 + 每次人工批准。App 一关，通道即断。

**日:** 真の 24/7 チャネルは Service Account + `op` CLI のみです。公式の AI エージェント連携（MCP Server / Shell Plugin / Agentic Autofill）はすべて 1Password デスクトップアプリの常駐と毎回の承認を前提としており、アプリを閉じると即座に使えなくなります。

**韩:** 진정한 24/7 채널은 Service Account + `op` CLI뿐입니다. 공식 AI 에이전트 통합(MCP Server, Shell Plugin, Agentic Autofill)은 모두 1Password 데스크톱 앱이 켜져 있고 매번 사람이 승인해야 하므로 앱을 닫으면 즉시 끊깁니다.

---

## 2. The Five Real-World Traps / 五个真实踩坑 / 実戦の5つの罠 / 실제 겪은 5가지 함정

### Trap 1 — "Remember approval for 24 hours" does NOT exist / "记住批准24小时"并不存在

**EN:** 1Password's CLI app-integration authorization actually expires after **10 minutes of inactivity, hard cap 12 hours**, and is **revoked immediately when the desktop app locks**. Every new terminal window requires re-authorization. There is no "approve once, remember 24h" setting for CLI. That setting belongs to browser-extension fills, not CLI auth.

**中:** 1Password 的 CLI 授权实际是**10 分钟不活动过期、硬上限 12 小时**，且**桌面 App 一锁定就全部撤销**。每个新终端窗口都要重新授权。CLI 没有"批准一次记住 24 小时"这个设定——那是浏览器扩展填充的设定，不是 CLI 的。

**日:** 1Password の CLI 連携の認可は実際には**10分間の非アクティブで失効し、ハードリミットは12時間**、さらに**デスクトップアプリをロックすると即座に全取り消し**です。新しいターミナルウィンドウごとに再認可が必要です。CLI に「一度承認すれば24時間記憶」という設定は存在しません（それはブラウザ拡張の入力設定であり、CLI 認証の話ではありません）。

**韩:** 1Password CLI 연동 승인은 실제로 **10분간 비활동 시 만료, 하드 상한 12시간**, 그리고 **데스크톱 앱 잠금 시 즉시 전부 취소**됩니다. 새 터미널 창마다 재승인이 필요합니다. CLI에는 "한 번 승인하면 24시간 기억" 설정이 없습니다. 그것은 브라우저 확장 자동입력 설정이지 CLI 인증 이야기가 아닙니다.

### Trap 2 — Cowork sandbox ignores your Mac's desktop app / Cowork 沙箱不认 Mac 桌面 App

**EN:** Claude Cowork runs in an isolated Linux VM. Its `op` binary never talks to your Mac's 1Password desktop app — it only authenticates via `OP_SERVICE_ACCOUNT_TOKEN`. So Touch ID approval and "remember" settings on your Mac have ZERO effect on Cowork sessions. That's why other chats kept saying "no token."

**中:** Claude Cowork 跑在隔离的 Linux VM 里，它的 `op` 从不跟你 Mac 的 1Password 桌面 App 对话——只认 `OP_SERVICE_ACCOUNT_TOKEN`。所以你在 Mac 上的 Touch ID 授权和"记住"设定对 Cowork 会话**完全无效**。这就是其他 chat 一直说"没有 token"的原因。

**日:** Claude Cowork は隔離された Linux VM で動作し、その `op` は Mac の 1Password デスクトップアプリと通信しません。認証は `OP_SERVICE_ACCOUNT_TOKEN` のみです。Mac での Touch ID 承認や「記憶」設定は Cowork セッションには**一切影響しません**。他のチャットが「トークンがない」と言い続けた理由はこれです。

**韩:** Claude Cowork는 격리된 Linux VM에서 실행되며, 그 `op`는 Mac의 1Password 데스크톱 앱과 통신하지 않습니다. 오직 `OP_SERVICE_ACCOUNT_TOKEN`으로만 인증합니다. Mac에서의 Touch ID 승인과 "기억" 설정은 Cowork 세션에 **전혀 영향이 없습니다**. 다른 채팅이 "토큰이 없다"고 계속 말했던 이유가 이것입니다.

### Trap 3 — `settings.json` env has NO hot reload / `settings.json` 的 env 没有热加载

**EN:** Environment variables from `~/.claude/settings.json` are read **only at session launch**. Editing it does not affect running sessions or other already-open chats. You MUST start a brand-new session to pick up the token. This is the #1 reason "it still doesn't work" after configuring.

**中:** `~/.claude/settings.json` 里的环境变量**只在会话启动时读取**。编辑它不影响正在运行的会话或已打开的聊天。**必须新开一个会话**才能带上 token。这是配置后"还是不工作"的头号原因。

**日:** `~/.claude/settings.json` の環境変数は**セッション起動時のみ読み込まれます**。編集しても実行中のセッションや開いているチャットには影響しません。トークンを反映するには**新しいセッションを起動する必要があります**。設定しても「動かない」最大の原因がこれです。

**韩:** `~/.claude/settings.json`의 환경 변수는 **세션 시작 시에만 읽힙니다**. 수정해도 실행 중인 세션이나 이미 열린 채팅에는 영향이 없습니다. 토큰을 적용하려면 **반드시 새 세션을 시작**해야 합니다. 설정 후에도 "안 된다"는 가장 큰 원인이 이것입니다.

### Trap 4 — Deleting the Service Account kills the token forever / 删除 Service Account 后 token 永久失效

**EN:** If you revoke/delete a Service Account in the 1Password console, **every token issued to it immediately returns `403 Forbidden (Service Account Deleted)`** — no recovery. You must create a NEW Service Account and paste the new `ops_...` token everywhere (sandbox bootstrap + `~/.claude/settings.json`).

**中:** 如果你在 1Password 控制台 revoke/删除 Service Account，它签发的**所有 token 立刻变 `403 Forbidden (Service Account Deleted)`**，无法恢复。必须**新建 Service Account**，把新 `ops_...` token 更新到所有地方（沙箱引导脚本 + `~/.claude/settings.json`）。

**日:** 1Password コンソールで Service Account を失効・削除すると、その発行済みの**全トークンが即座に `403 Forbidden (Service Account Deleted)`** となり、復旧できません。**新しい Service Account を作成**し、新しい `ops_...` トークンを全箇所（サンドボックス起動スクリプト + `~/.claude/settings.json`）に反映する必要があります。

**韩:** 1Password 콘솔에서 Service Account를 해지/삭제하면 발급된 **모든 토큰이 즉시 `403 Forbidden (Service Account Deleted)`**가 되며 복구할 수 없습니다. **새 Service Account를 생성**하고 새 `ops_...` 토큰을 모든 곳(샌드박스 부트스트랩 스크립트 + `~/.claude/settings.json`)에 반영해야 합니다.

### Trap 5 — Sandbox proxy vars hang `op` / 沙箱代理变量会让 op 挂起

**EN:** In the Cowork sandbox, malformed `HTTP_PROXY`/`NO_PROXY` (e.g. IPv6 entries) can make `op` hang. Strip them before invoking `op`:

```bash
env -u HTTP_PROXY -u HTTPS_PROXY -u http_proxy -u https_proxy \
    -u ALL_PROXY -u all_proxy -u NO_PROXY -u no_proxy op ...
```

**中:** Cowork 沙箱里畸形的 `HTTP_PROXY`/`NO_PROXY`（如 IPv6 条目）会让 `op` 挂起。调用 `op` 前先清掉它们（见上）。

**日:** Cowork サンドボックスの不正な `HTTP_PROXY`/`NO_PROXY`（IPv6 エントリ等）で `op` がハングする場合があります。`op` を呼ぶ前に上記のように環境変数を除去してください。

**韩:** Cowork 샌드박스의 잘못된 `HTTP_PROXY`/`NO_PROXY`(예: IPv6 항목) 때문에 `op`가 멈출 수 있습니다. 위와 같이 `op` 호출 전에 제거하세요.

---

## 3. Working Recipe / 可用配方 / 動作するレシピ / 동작하는 레시피

### Part A — One-time: create the Service Account
**中:** 在 1Password 控制台新建只读 Service Account（仅 `Claude Code` vault，`read_items`），保存 `ops_...` token。
**EN:** Create a read-only Service Account (only the `Claude Code` vault, `read_items`), save the `ops_...` token.
**日:** 読み取り専用の Service Account を作成（`Claude Code` vault のみ、`read_items`）、`ops_...` トークンを保存。
**韩:** 읽기 전용 Service Account 생성(`Claude Code` vault만, `read_items`), `ops_...` 토큰 저장.

### Part B — Claude Code (macOS): inject token into env
```json
{ "env": { "OP_SERVICE_ACCOUNT_TOKEN": "ops_..." } }
```
in `~/.claude/settings.json`, then **restart all sessions**.

### Part C — Cowork sandbox: bootstrap script
```bash
. /path/to/1password/op_env.sh     # sets token + finds op
op read "op://Claude Code/<ITEM_ID>/credential"
```
Put `op` + `op_env.sh` in the persistent workspace (the VM resets otherwise).

---

## 4. Verification Checklist / 验证清单 / 検証チェックリスト / 검증 체크리스트

- [ ] `op whoami` → your team URL + `SERVICE_ACCOUNT`
- [ ] `op vault list` → shows `Claude Code`
- [ ] `op read "op://Claude Code/<ITEM_ID>/credential"` returns a value
- [ ] After editing `settings.json`, a **brand-new** session picks up the token
- [ ] GitHub key readable automatically by the agent (no human paste)
- [ ] No real token/ID/account string in any committed file

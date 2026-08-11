# 1Password 24/7 待命 — 实战经验（中文）

> 将 1Password 接入 Claude Cowork / Claude Code 作为 24/7 凭据通道的真实踩坑与可用配方。
> 参考链接：[docs/references.md](references.md) · 一键复制 Prompt：[../README.md](../README.md)

---

## 1. 核心结论

| 通道 | 真 24/7？ | 需桌面 App？ | 每次要人批？ |
|---|---|---|---|
| **Service Account + `op` CLI** | ✅ | ❌ | ❌ |
| 1Password MCP Server | ❌ | ✅ | ✅ |
| Shell Plugins | ❌ | ✅ | ✅ (Touch ID) |
| Agentic Autofill | ❌ | ✅ | ✅ |

**只有 Service Account + `op` CLI 是真正的 24/7 通道。** 官方所有"AI agent 集成"（MCP Server、Shell Plugin、Agentic Autofill）都依赖 1Password 桌面 App 常开 + 每次人工批准。App 一关，通道即断。

```
┌──────────────────┐        ┌─────────────────────────────┐
│  Claude Cowork   │        │  1Password 桌面 App          │
│  (Linux 沙箱)    │  ✗ 不   │  (你的 Mac)                 │
│  op 只读 token   │◄──────►│  Touch ID / 批准弹窗         │
└──────────────────┘ 与App   └─────────────────────────────┘
        │ 通信
        ▼
┌──────────────────────────────────────┐
│ 1Password API  ◄── OP_SERVICE_ACCOUNT_TOKEN  │  ✅ 真正的通道
└──────────────────────────────────────┘
```

---

## 2. 五个真实踩坑

### 坑 1 — "记住批准 24 小时"并不存在

- 1Password CLI 的 App 集成授权实际是**10 分钟不活动过期**，**硬上限 12 小时**。
- **桌面 App 一锁定，所有已授权立即撤销。**
- **每个新终端窗口都要重新授权。**
- CLI 没有"批准一次记住 24 小时"这个设定——那是浏览器扩展自动填充的设定，不是 CLI 认证。

**官方文档**：[1Password CLI app integration security](https://www.1password.dev/cli/app-integration-security) — 看 "Authorization model" 一节。

### 坑 2 — Cowork 沙箱不认你的 Mac 桌面 App

- Claude Cowork 跑在**隔离的 Linux VM** 里，它的 `op` **从不跟你的 Mac 1Password 桌面 App 通信**。
- 它**只认** `OP_SERVICE_ACCOUNT_TOKEN`。
- 所以你在 Mac 上的 Touch ID 授权和"记住"设定对 Cowork 会话**完全无效**。
- 这就是其他 Cowork chat 一直说"没有 token / 不行"的原因。

```
你的 Mac:    Touch ID → 1Password App → op (Mac 终端)     ✅ 这里有效
Cowork VM:   op ──与你的 App 无通道──→  1Password API     ❌ 只能靠 token
```

### 坑 3 — `settings.json` 的 env 没有热加载

- `~/.claude/settings.json` 里的环境变量**只在会话启动时读取**。
- 编辑文件**不影响**正在运行的会话或已打开的聊天。
- **必须新开一个会话**才能带上 token。
- 这是配置后"还是不工作"的头号原因。

### 坑 4 — 删除 Service Account 后 token 永久失效

- 如果你在控制台 revoke/删除 Service Account，它签发的**所有 token 立刻变 `403 Forbidden (Service Account Deleted)`**。
- **无法恢复**。必须**新建 Service Account**，把新 `ops_...` token 更新到：
  - 沙箱引导脚本
  - `~/.claude/settings.json`（以及任何内嵌 token 的自包含技能）

### 坑 5 — 沙箱代理变量让 `op` 挂起

- Cowork 沙箱里畸形的 `HTTP_PROXY`/`NO_PROXY`（如 IPv6 条目）会让 `op` 挂起。
- 调用 `op` 前先清掉它们：

```bash
env -u HTTP_PROXY -u HTTPS_PROXY -u http_proxy -u https_proxy \
    -u ALL_PROXY -u all_proxy -u NO_PROXY -u no_proxy op ...
```

---

## 3. 可用配方

### 第一步 — 一次性创建 Service Account

1. https://start.1password.com → **Developer → Service Accounts** → **Create**。
2. 只给目标 vault（如 `Claude Code`）授权，权限**只勾 `read_items`**。
3. 复制 `ops_...` token（**只显示一次**）。

### 第二步 — Claude Code（macOS）

1. `brew install 1password-cli`
2. 合并进 `~/.claude/settings.json`：
   ```json
   { "env": { "OP_SERVICE_ACCOUNT_TOKEN": "ops_..." } }
   ```
3. **重启所有会话**（env 只在启动时加载）。

### 第三步 — Claude Cowork 沙箱

1. 把 `op` + 引导脚本放在**持久化 workspace**（VM 会重置 `/tmp` 和 home）。
2. 引导脚本必须：从 env 或 `0600` 文件读 token、找到 `op`、用 `op whoami` 自检。
3. 每个新会话：
   ```bash
   . /path/to/1password/op_env.sh
   op read "op://Claude Code/<条目ID>/credential"
   ```

---

## 4. 验证清单

- [ ] `op whoami` → 你的团队 URL + `SERVICE_ACCOUNT`
- [ ] `op vault list` → 显示目标 vault
- [ ] `op read "op://<VAULT>/<条目ID>/credential"` 能返回值
- [ ] 编辑 `settings.json` 后，**全新会话**能带上 token
- [ ] agent 能自己 `op read` 取 key（无需人工贴）
- [ ] 任何提交的文件里没有真实 token / 条目 ID / 账户信息

---

## 5. 安全

- token 是**只读 vault 钥匙**。不要提交、不要贴在聊天里、不要写进 agent 记忆。
- **最小权限**：只读 + 只给 agent 需要的那个 vault。
- **轮换**：控制台 → Developer → Service Accounts → revoke 旧 SA → 新建 → 更新所有位置。
- **自包含技能**：如果你把 token 内嵌进技能让所有 chat 都能用，要明白——技能被分享/泄露 = token 泄露。

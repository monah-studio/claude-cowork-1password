# Official References / 官方参考 / 公式リファレンス / 공식 참조

> Key official docs behind the lessons in this repo.
> 本仓库经验所依据的官方文档。
> このリポジトリの教訓の根拠となる公式ドキュメント。
> 이 저장소 교훈의 근거가 되는 공식 문서.

## ⭐ Authorization / 授权 / 認可 / 인가 (most important — the "12 hours" facts)

| Doc | Why it matters |
|---|---|
| [1Password CLI app integration security](https://www.1password.dev/cli/app-integration-security) | ⭐ **THE source for the real auth model**: 10-min inactivity expiry, **12-hour hard cap**, revoked on app lock, per-terminal re-auth. |
| [Use the 1Password desktop app to sign in to 1Password CLI](https://www.1password.dev/cli/app-integration) | Set up the app integration + Touch ID on macOS. |

> **EN:** The "remember approval" you may have seen in 1Password settings belongs to the browser extension, not CLI. For CLI, authorization expires after 10 min inactivity / hard cap 12 h, and dies when the app locks. Verified in the security doc above.
> **中:** 你在 1Password 设置里看到的"记住批准"属于浏览器扩展，不属于 CLI。CLI 授权是 10 分钟不活动过期 / 硬上限 12 小时，App 一锁即失效。见上面安全文档。
> **日:** 1Password 設定の「承認を記憶」はブラウザ拡張のもので、CLI のものではありません。CLI の認可は 10 分非活動で失効 / ハード上限 12 時間、アプリロックで消滅します。上記セキュリティドキュメントで確認済み。
> **韩:** 1Password 설정의 "승인 기억"은 브라우저 확장용이며 CLI용이 아닙니다. CLI 인가는 비활동 10분 만료 / 하드 상한 12시간, 앱 잠금 시 소멸합니다. 위 보안 문서에서 확인됨.

## Service Accounts / 服务账户 / サービスアカウント / 서비스 계정

| Doc | Why it matters |
|---|---|
| [Service Accounts overview](https://www.1password.dev/service-accounts/overview) | What service accounts are, use cases, least privilege. |
| [Get started with Service Accounts](https://www.1password.dev/service-accounts/get-started) | Create one, permissions (`read_items`), token shown once, **can't access Personal vault**. |
| [Use a service account with 1Password CLI](https://www.1password.dev/service-accounts/use-with-1password-cli) | Set `OP_SERVICE_ACCOUNT_TOKEN`, minimum op CLI version. |
| [Service account security](https://www.1password.dev/service-accounts/security) | Token security, rotation. |

## CLI / 命令行 / コマンドライン / CLI

| Doc | Why it matters |
|---|---|
| [1Password CLI overview](https://www.1password.dev/cli) | Install, commands, auth modes. |
| [Secret references (`op://`)](https://www.1password.dev/cli/secret-references) | How `op read` / `op run` / `op inject` resolve `op://vault/item/field`. |
| [1Password CLI reference](https://www.1password.dev/cli/reference) | Full command reference. |

## AI agent integrations / AI 集成 / AI 統合 / AI 통합

| Doc | Why it matters |
|---|---|
| [1Password MCP Server](https://www.1password.dev/environments/mcp-server) | The official MCP server (requires desktop app, not 24/7). |
| [1Password agent hooks](https://www.1password.dev/agent-hooks) | Validate 1Password config in agents/IDEs (Claude Code, Cursor, etc.). |
| [Secure AI access](https://www.1password.dev/get-started/secure-ai-access) | Overall guidance: API keys, MCP config, browser autofill. |
| [Secure Agentic Autofill](https://www.1password.dev/agentic-autofill) | Browser-based agent login via encrypted channel + approval (not 24/7). |
| [Shell Plugins](https://www.1password.dev/cli/shell-plugins) | `op plugin init claude` — inject API keys via Touch ID (not 24/7). |

## SDKs / 开发工具包 / SDK / SDK

| Doc | Why it matters |
|---|---|
| [1Password SDKs overview](https://www.1password.dev/sdks/overview) | Go / JavaScript / Python SDKs, service-account auth. |
| [SDK concepts](https://www.1password.dev/sdks/concepts) | Auth, autofill, environments, vault permissions. |

## Security model / 安全模型 / セキュリティモデル / 보안 모델

| Doc | Why it matters |
|---|---|
| [Secrets automation overview](https://www.1password.dev/secrets-automation) | Service accounts vs Connect servers. |
| [Developer Watchtower](https://www.1password.dev/watchtower) | Detect leaked secrets on disk. |
| [1Password Connect overview](https://www.1password.dev/connect/overview) | Self-hosted Connect server for orgs. |

---

## LLM-friendly index / AI 可读索引 / AI 可読インデックス / AI 읽기용 인덱스

- Full docs index (llmstxt): [https://www.1password.dev/llms.txt](https://www.1password.dev/llms.txt)
- All pages concatenated: [https://www.1password.dev/llms-full.txt](https://www.1password.dev/llms-full.txt)
- Per-page Markdown: append `.md` to any page URL, e.g. [https://www.1password.dev/cli/app-integration-security.md](https://www.1password.dev/cli/app-integration-security.md)

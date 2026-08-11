# 1Password 24/7 대기 — 실전 교훈 (한국어)

> 1Password를 Claude Cowork / Claude Code에 24/7 자격 증명 채널로 연결하면서 얻은 실제 함정과 작동하는 레시피.
> 참고 링크: [docs/references.md](references.md) · 원클릭 프롬프트: [../README.md](../README.md)

---

## 1. 핵심 결론

| 채널 | 진정한 24/7? | 데스크톱 앱 필요? | 매번 사람 승인? |
|---|---|---|---|
| **Service Account + `op` CLI** | ✅ | ❌ | ❌ |
| 1Password MCP Server | ❌ | ✅ | ✅ |
| Shell Plugins | ❌ | ✅ | ✅ (Touch ID) |
| Agentic Autofill | ❌ | ✅ | ✅ |

**진정한 24/7 채널은 Service Account + `op` CLI뿐입니다.** 공식 AI 에이전트 통합(MCP Server, Shell Plugin, Agentic Autofill)은 모두 1Password 데스크톱 앱이 켜져 있고 매번 사람이 승인해야 하므로, 앱을 닫으면 즉시 끊깁니다.

```
┌──────────────────┐        ┌─────────────────────────────┐
│  Claude Cowork   │        │  1Password 데스크톱 앱       │
│  (Linux 샌드박스) │  ✗ 통신  │  (당신의 Mac)              │
│  op는 token만    │◄──────►│  Touch ID / 승인 팝업        │
└──────────────────┘  안 함  └─────────────────────────────┘
        │
        ▼
┌──────────────────────────────────────┐
│ 1Password API  ◄── OP_SERVICE_ACCOUNT_TOKEN  │  ✅ 진짜 채널
└──────────────────────────────────────┘
```

---

## 2. 실제 겪은 5가지 함정

### 함정 1 — "승인 24시간 기억"은 존재하지 않음

- 1Password CLI의 앱 통합 인가는 실제로 **비활동 10분 후 만료**, **하드 상한 12시간**.
- **데스크톱 앱이 잠기면 모든 인가가 즉시 취소.**
- **새 터미널 창마다 재인가가 필요.**
- CLI에는 "한 번 승인하면 24시간 기억" 설정이 **없습니다**. 그것은 브라우저 확장 자동입력 설정이지, CLI 인증 이야기가 아닙니다.

**공식 문서** : [1Password CLI app integration security](https://www.1password.dev/cli/app-integration-security) — "Authorization model" 섹션 참조.

### 함정 2 — Cowork 샌드박스는 Mac 데스크톱 앱을 무시함

- Claude Cowork는 **격리된 Linux VM**에서 실행되며, 그 `op`는 **Mac의 1Password 데스크톱 앱과 통신하지 않습니다**.
- 인증은 **`OP_SERVICE_ACCOUNT_TOKEN`으로만** 합니다.
- 따라서 Mac에서의 Touch ID 승인과 "기억" 설정은 Cowork 세션에 **전혀 영향이 없습니다**.
- 이것이 다른 Cowork 채팅이 "토큰이 없다 / 안 된다"고 계속 말했던 이유입니다.

```
당신의 Mac:  Touch ID → 1Password 앱 → op (Mac 터미널)   ✅ 여기서 유효
Cowork VM:   op ──당신의 앱과 통신 없음──→ 1Password API  ❌ token만 가능
```

### 함정 3 — `settings.json`의 env는 핫 리로드 없음

- `~/.claude/settings.json`의 환경 변수는 **세션 시작 시에만 읽힙니다**.
- 파일을 편집해도 **실행 중인 세션이나 이미 열린 채팅에는 영향이 없습니다**.
- 토큰을 적용하려면 **반드시 새 세션을 시작**해야 합니다.
- 설정 후에도 "안 된다"는 가장 큰 원인이 이것입니다.

### 함정 4 — Service Account를 삭제하면 토큰은 영구히 무효

- 콘솔에서 Service Account를 해지/삭제하면 발급된 **모든 토큰이 즉시 `403 Forbidden (Service Account Deleted)`**가 됩니다.
- **복구는 불가능**합니다. **새 Service Account를 생성**하고 새 `ops_...` 토큰을 다음 위치에 반영해야 합니다:
  - 샌드박스 부트스트랩 스크립트
  - `~/.claude/settings.json` (그리고 토큰을 내장한 자기완결형 스킬)

### 함정 5 — 샌드박스 프록시 변수가 `op`를 멈추게 함

- Cowork 샌드박스의 잘못된 `HTTP_PROXY`/`NO_PROXY`(예: IPv6 항목) 때문에 `op`가 멈출 수 있습니다.
- `op` 호출 전에 제거하세요:

```bash
env -u HTTP_PROXY -u HTTPS_PROXY -u http_proxy -u https_proxy \
    -u ALL_PROXY -u all_proxy -u NO_PROXY -u no_proxy op ...
```

---

## 3. 작동하는 레시피

### Part A — 일회성: Service Account 생성

1. https://start.1password.com → **Developer → Service Accounts** → **Create**.
2. 대상 vault(예: `Claude Code`)에만 부여, 권한은 **`read_items`만**.
3. `ops_...` 토큰 복사(**한 번만 표시**).

### Part B — Claude Code (macOS)

1. `brew install 1password-cli`
2. `~/.claude/settings.json`에 병합:
   ```json
   { "env": { "OP_SERVICE_ACCOUNT_TOKEN": "ops_..." } }
   ```
3. **모든 세션 재시작** (env는 시작 시에만 로드).

### Part C — Claude Cowork 샌드박스

1. `op` + 부트스트랩 스크립트를 **영구 워크스페이스**에 배치 (VM은 `/tmp`와 home을 리셋).
2. 부트스트랩 스크립트는: env 또는 `0600` 파일에서 토큰 읽기, `op` 찾기, `op whoami`로 자체 점검.
3. 각 새 세션:
   ```bash
   . /path/to/1password/op_env.sh
   op read "op://Claude Code/<ITEM_ID>/credential"
   ```

---

## 4. 검증 체크리스트

- [ ] `op whoami` → 팀 URL + `SERVICE_ACCOUNT`
- [ ] `op vault list` → 대상 vault 표시
- [ ] `op read "op://<VAULT>/<ITEM_ID>/credential"`가 값을 반환
- [ ] `settings.json` 편집 후 **완전히 새 세션**이 토큰을 가져감
- [ ] 에이전트가 스스로 `op read`로 key를 가져올 수 있음 (수동 입력 불필요)
- [ ] 커밋한 파일에 실제 토큰 / 항목 ID / 계정 정보 없음

---

## 5. 보안

- 토큰은 **읽기 전용 vault 키**입니다. 커밋하지 말고, 채팅에 붙여넣지 말고, 에이전트 메모리에 쓰지 마세요.
- **최소 권한**: 읽기 전용 + 에이전트가 필요한 vault 하나만.
- **회전**: 콘솔 → Developer → Service Accounts → 기존 SA 해지 → 새로 생성 → 모든 위치 갱신.
- **자기완결형 스킬**: 토큰을 스킬에 내장해 모든 채팅에서 쓰게 한다면, 스킬 공유/유출 = 토큰 유출임을 이해하세요.

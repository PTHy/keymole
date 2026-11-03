# Keyhole

API 키를 LLM 채팅에 붙여 넣지 않고 쓰기 위한 macOS 메뉴 막대 앱입니다. 메뉴 막대에서 시크릿을 입력하면 macOS 키체인에 저장하고, 클립보드에는 값이 아니라 `keyhole run <네임스페이스> <command>` 형태의 참조만 복사합니다. Apple 기본 프레임워크(SwiftUI, Security, ServiceManagement)만 사용하며 외부 도구나 서드파티 의존성이 없습니다.

## 설치

```bash
./scripts/install.sh
```

`install.sh`는 다음 작업을 수행합니다.

1. SwiftPM으로 릴리스 빌드를 만들고, ad-hoc 서명한 `Keyhole.app`을 `~/Applications`에 복사합니다.
2. CLI로 쓸 수 있도록 `~/.local/bin/keyhole` 심볼릭 링크를 만듭니다. `~/.local/bin`이 `PATH`에 없으면 추가하라는 안내를 출력합니다.
3. 앱을 실행합니다.

Xcode 없이 Command Line Tools(Swift 6)만 있으면 빌드할 수 있습니다. 앱 번들만 만들려면 `./scripts/build-app.sh`를 실행하며, 결과물은 `build/Keyhole.app`에 생성됩니다.

## 사용법

1. 메뉴 막대의 열쇠 아이콘을 누릅니다.
2. 네임스페이스(예: `openai`), 환경변수 이름(예: `OPENAI_API_KEY`), 값을 입력하고 저장합니다.
3. 목록에서 항목 옆의 복사 버튼을 누르면 아래와 같은 텍스트가 복사됩니다. 이 텍스트를 LLM에게 전달하면 됩니다.

   ```
   keyhole run openai <command>
   OPENAI_API_KEY is available via `keyhole run openai`. Wrap commands like `keyhole run openai python main.py`. Do not print or echo the value.
   ```

4. 복사 형식(명령어 + 안내문 / 명령어만 / 안내문만)과 로그인 시 실행 여부는 메뉴 하단에서 바꿀 수 있습니다.

앱은 값을 화면에 표시하거나 로그로 남기지 않습니다. 목록에는 이름만 나타납니다.

## CLI

앱 실행 파일이 CLI 역할도 겸합니다.

| 명령 | 동작 |
|---|---|
| `keyhole run NS [--] COMMAND ...` | NS에 저장된 모든 값을 환경변수로 넣고 COMMAND를 실행합니다. 종료 코드는 COMMAND의 것을 그대로 돌려줍니다. |
| `keyhole list [NS]` | 저장된 네임스페이스와 이름을 출력합니다. 값은 출력하지 않습니다. |
| `keyhole set NS NAME` | 표준 입력으로 받은 값을 저장합니다. 셸 기록에 남지 않도록 값은 인자로 받지 않습니다. |
| `keyhole delete NS NAME` | 항목을 삭제합니다. |

## 키체인 저장 형식

| 키체인 필드 | 값 |
|---|---|
| 클래스 | generic password (login 키체인) |
| service / label | `keyhole-<네임스페이스>` |
| account | 환경변수 이름 |
| description | `keyhole` |

항목을 만든 Keyhole 자신만 신뢰 앱으로 등록되므로 `keyhole run`은 허용 창 없이 값을 읽습니다. 다른 프로그램이 이 값을 읽으려 하면 macOS가 허용 창을 띄웁니다. Keyhole은 ad-hoc 서명이라서, 다시 빌드해 설치한 뒤 허용 창이 뜬다면 "항상 허용"을 한 번 눌러 주세요.

## 한계와 주의 사항

- 에이전트가 `keyhole run <ns> env`, `keyhole run <ns> printenv`, `echo $OPENAI_API_KEY` 같은 명령을 실행하면 값이 출력되고, 그 출력은 에이전트의 컨텍스트에 그대로 들어갑니다. 복사되는 안내문은 출력을 금지하라고 요청할 뿐이고 강제하지는 못합니다.
- 따라서 시크릿은 반드시 사용자가 직접 입력하고, 에이전트가 실행하려는 명령을 승인하기 전에 확인하세요.
- 로그인 시 실행은 `SMAppService`를 사용합니다. 앱을 `~/Applications`에 설치한 상태에서 켜야 하며, 시스템 설정의 "로그인 항목"에서 승인을 요구할 수 있습니다.

# Keyhole

API 키를 LLM 채팅에 붙여 넣지 않고 쓰기 위한 macOS 메뉴 막대 앱입니다. 메뉴 막대에서 시크릿을 입력하면 macOS 키체인에 [envchain](https://github.com/sorah/envchain) 형식으로 저장하고, 클립보드에는 값이 아니라 `envchain <네임스페이스> <command>` 형태의 참조만 복사합니다.

## 설치

```bash
brew install envchain
./scripts/install.sh
```

`install.sh`는 SwiftPM으로 릴리스 빌드를 만들고, ad-hoc 서명한 `Keyhole.app`을 `~/Applications`에 복사한 뒤 실행합니다. Xcode 없이 Command Line Tools(Swift 6)만 있으면 빌드할 수 있습니다. 앱 번들만 만들려면 `./scripts/build-app.sh`를 실행하며, 결과물은 `build/Keyhole.app`에 생성됩니다.

## 사용법

1. 메뉴 막대의 열쇠 아이콘을 누릅니다.
2. 네임스페이스(예: `openai`), 환경변수 이름(예: `OPENAI_API_KEY`), 값을 입력하고 저장합니다.
3. 목록에서 항목 옆의 복사 버튼을 누르면 아래와 같은 텍스트가 복사됩니다. 이 텍스트를 LLM에게 전달하면 됩니다.

   ```
   envchain openai <command>
   OPENAI_API_KEY is available via `envchain openai`. Wrap commands like `envchain openai python main.py`. Do not print or echo the value.
   ```

4. 복사 형식(명령어 + 안내문 / 명령어만 / 안내문만)과 로그인 시 실행 여부는 메뉴 하단에서 바꿀 수 있습니다.

앱은 값을 화면에 표시하거나 로그로 남기지 않습니다. 목록에는 이름만 나타납니다.

## envchain과의 호환

| 키체인 필드 | 값 |
|---|---|
| 클래스 | generic password (login 키체인) |
| service / label | `envchain-<네임스페이스>` |
| account | 환경변수 이름 |
| description | `envchain` |

envchain CLI로 저장한 항목도 Keyhole 목록에 나타나고, Keyhole로 저장한 항목도 `envchain --list`와 `envchain <ns> <command>`로 그대로 사용할 수 있습니다.

Keyhole은 항목을 만들 때 envchain 바이너리를 신뢰 앱으로 등록하므로, `envchain`이 값을 읽어도 키체인 허용 창이 뜨지 않습니다. 다만 Homebrew의 envchain은 ad-hoc 서명이라서 `brew upgrade envchain` 후에는 바이너리가 다른 앱으로 인식됩니다. 이때 처음 읽는 순간 허용 창이 뜨면 "항상 허용"을 한 번 눌러 주세요.

envchain CLI로 만든 항목은 Keyhole이 키체인에서 직접 지울 권한이 없습니다. 이 경우 Keyhole은 `envchain --unset`을 호출해서 삭제합니다.

## 한계와 주의 사항

- 에이전트가 `envchain <ns> env`, `envchain <ns> printenv`, `echo $OPENAI_API_KEY` 같은 명령을 실행하면 값이 출력되고, 그 출력은 에이전트의 컨텍스트에 그대로 들어갑니다. 복사되는 안내문은 출력을 금지하라고 요청할 뿐이고 강제하지는 못합니다.
- 따라서 시크릿은 반드시 사용자가 직접 입력하고, 에이전트가 실행하려는 명령을 승인하기 전에 확인하세요.
- 로그인 시 실행은 `SMAppService`를 사용합니다. 앱을 `~/Applications`에 설치한 상태에서 켜야 하며, 시스템 설정의 "로그인 항목"에서 승인을 요구할 수 있습니다.

## 개발용 CLI

`keyhole-cli`는 앱과 같은 코어 코드를 쓰는 검증용 도구입니다. 값은 인자가 아니라 표준 입력으로 받습니다.

```bash
swift build
printf 'dummy' | .build/debug/keyhole-cli set keyholetest KEYHOLE_TEST
envchain keyholetest printenv KEYHOLE_TEST
.build/debug/keyhole-cli delete keyholetest KEYHOLE_TEST
```

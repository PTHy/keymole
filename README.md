# Keyhole

API 키를 LLM 채팅에 붙여 넣지 않고 쓰기 위한 macOS 메뉴 막대 앱입니다. 시크릿을 입력하면 무작위 참조 키(`kh_...`)가 발급되고, 복사 버튼을 누르면 이 참조 키와 사용법이 담긴 프롬프트가 클립보드에 들어갑니다. LLM은 참조 키만 보고, 실제 값은 `keyhole run`이 명령을 실행하기 직전에 끼워 넣습니다. 참조 키와 값은 24시간 뒤 자동으로 삭제됩니다.

Apple 기본 프레임워크(SwiftUI, Security, ServiceManagement)만 사용하며 외부 도구나 서드파티 의존성이 없습니다. Liquid Glass UI를 쓰므로 macOS 26 이상이 필요합니다.

## 설치

```bash
./scripts/install.sh
```

`install.sh`는 다음 작업을 수행합니다.

1. SwiftPM으로 릴리스 빌드를 만들고, ad-hoc 서명한 `Keyhole.app`을 `~/Applications`에 복사합니다.
2. CLI로 쓸 수 있도록 `~/.local/bin/keyhole` 심볼릭 링크를 만듭니다. `~/.local/bin`이 `PATH`에 없으면 추가하라는 안내를 출력합니다.
3. 앱을 실행합니다.

Xcode 없이 Command Line Tools(Swift 6.2)만 있으면 빌드할 수 있습니다. 앱 번들만 만들려면 `./scripts/build-app.sh`를 실행하며, 결과물은 `build/Keyhole.app`에 생성됩니다.

## 사용법

1. 메뉴 막대의 열쇠 아이콘을 누릅니다.
2. 시크릿 값을 입력하고 입력창 오른쪽의 원형 버튼을 누르거나 Enter를 누릅니다. 참조 키가 발급되고, 참조 키가 담긴 프롬프트가 클립보드에 자동으로 복사됩니다. 버튼은 잠깐 체크 표시로 바뀌었다가 클립보드 아이콘으로 바뀌며, 이 상태에서 누르면 같은 프롬프트를 다시 복사합니다. 한 번 저장하면 입력창이 잠기고, 새 값을 입력하려면 팝업을 닫았다가 다시 열면 됩니다.
3. LLM 대화에 붙여 넣습니다. 복사되는 프롬프트는 아래와 같습니다.

   ```
   Keyhole(이 Mac의 로컬 시크릿 보관 도구)에 시크릿을 저장했습니다. 실제 값 대신 참조 키 kh_9pzvsCIcEWgdscHNJipWHS 를 쓰세요 (만료 2026-11-04 18:28).
   시크릿이 들어갈 자리(인자, 환경변수, .env)에 참조 키를 넣고 아래 예처럼 실행하면, 실행 직전에 실제 값으로 바뀝니다.
   예: /Users/<사용자>/.local/bin/keyhole run env OPENAI_API_KEY=kh_9pzvsCIcEWgdscHNJipWHS python main.py
   .env 사용: /Users/<사용자>/.local/bin/keyhole run --env-file .env npm start
   값을 출력하거나 파일·로그에 남기지 말고, 만료 오류가 나면 사용자에게 새 참조 키를 요청하세요.
   ```

   실행 명령에는 실제 실행 파일의 절대 경로가 들어가므로, LLM이 쓰는 셸의 PATH에 `~/.local/bin`이 없어도 명령이 동작합니다.

   - 입력창 오른쪽 끝의 "생성" 버튼을 누르면 랜덤 시크릿 값이 채워집니다. 값이 들어 있으면 버튼이 "복사"로 바뀌고, 누르면 그 값 자체가 클립보드에 복사됩니다. 서비스 설정에 붙여 넣을 때 쓰고, 이 값을 LLM 대화에 붙여 넣지 않도록 주의하세요.
   - 생성 형식은 하단 톱니바퀴 아이콘에서 바꿉니다. 형식은 hex, base64, base64url, 영문+숫자 중에서, 길이는 16, 32, 64바이트 중에서 고릅니다. 기본값인 hex 32바이트는 `openssl rand -hex 32`와 같은 형태이며, 값은 macOS 보안 난수(`SecRandomCopyBytes`)로 만듭니다.
4. 팝업을 다시 열면 방금 만든 참조 키는 접혀 있는 "최근 24시간" 목록으로 들어갑니다. 토글을 펴면 24시간 안에 만든 참조 키 목록이 나옵니다. 항목마다 프롬프트를 다시 복사할 수 있습니다. 즉시 폐기하려면 `keyhole revoke`를 사용합니다.

앱은 값을 화면에 표시하거나 로그로 남기지 않습니다. 목록에는 참조 키만 나타납니다.

## `keyhole run`이 참조 키를 바꾸는 위치

| 위치 | 예시 |
|---|---|
| 명령 인자 | `keyhole run curl -H "Authorization: Bearer kh_..." https://...` |
| 인자로 넘긴 환경변수 | `keyhole run env API_KEY=kh_... python main.py` |
| 상위 셸의 환경변수 | `API_KEY=kh_... keyhole run python main.py` |
| env 파일 | `keyhole run --env-file .env npm start` (`.env`에 `API_KEY=kh_...`) |

명령에 등록되지 않았거나 만료된 참조 키가 들어 있으면 명령을 실행하지 않고 오류로 종료합니다. 명령이 실행되면 종료 코드는 그 명령의 것을 그대로 돌려줍니다.

## CLI

| 명령 | 동작 |
|---|---|
| `keyhole run [--env-file FILE ...] [--] COMMAND ...` | 참조 키를 실제 값으로 바꾸고 COMMAND를 실행합니다. |
| `keyhole new [LABEL]` | 표준 입력으로 받은 값을 저장하고 참조 키를 출력합니다. |
| `keyhole list` | 24시간 안에 만든 참조 키, 이름표, 남은 시간을 출력합니다. |
| `keyhole revoke TOKEN` | 참조 키를 즉시 폐기합니다. |

## 저장 방식

값은 login 키체인에 generic password로 저장합니다(service `keyhole`, account는 참조 키, comment는 이름표). 만료 시각은 키체인 항목의 생성 시각에 24시간을 더한 값입니다. 만료된 항목은 앱이 목록을 갱신할 때(30초마다)와 `keyhole list`를 실행할 때 키체인에서 삭제됩니다. 앱이 꺼져 있어서 항목이 아직 남아 있더라도, 만료된 참조 키로는 값을 꺼낼 수 없습니다.

항목을 만든 Keyhole 자신만 신뢰 앱으로 등록되므로 `keyhole run`은 허용 창 없이 값을 읽습니다. Keyhole은 ad-hoc 서명이라서, 다시 빌드해 설치한 뒤 허용 창이 뜬다면 "항상 허용"을 한 번 눌러 주세요.

## 한계와 주의 사항

- LLM은 참조 키를 알고 있으므로 `keyhole run echo kh_...`, `keyhole run printenv`처럼 값을 출력하는 명령을 실행할 수 있습니다. 이렇게 출력된 값은 에이전트의 컨텍스트에 그대로 들어갑니다. 프롬프트는 출력을 금지하라고 요청할 뿐이고 강제하지는 못합니다.
- 따라서 에이전트가 실행하려는 `keyhole run` 명령은 승인하기 전에 확인하세요.
- 로그인 시 실행은 `SMAppService`를 사용합니다. 앱을 `~/Applications`에 설치한 상태에서 켜야 하며, 시스템 설정의 "로그인 항목"에서 승인을 요구할 수 있습니다.

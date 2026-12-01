# Keymole

[English](README.en.md)

API 키를 LLM 채팅에 붙여 넣지 않고 쓰기 위한 macOS 메뉴 막대 앱입니다. 시크릿을 입력하면 무작위 참조 키(`km_...`)가 발급되고, 복사 버튼을 누르면 이 참조 키와 사용법이 담긴 프롬프트가 클립보드에 들어갑니다. LLM은 참조 키만 보고, 실제 값은 `keymole apply`가 파일에 넣거나 `keymole run`이 명령을 실행하기 직전에 끼워 넣습니다. 참조 키의 유효 시간은 설정에서 1일, 7일, 30일 중에서 고르며 기본값은 7일입니다. 만료된 참조 키로는 값을 꺼낼 수 없고, 해당 키체인 항목은 앱이 목록을 갱신할 때(30초마다)와 `keymole list`를 실행할 때 삭제됩니다.

Apple 기본 프레임워크(SwiftUI, Security, ServiceManagement, CryptoKit, LocalAuthentication)만 사용하며 외부 도구나 서드파티 의존성이 없습니다. 실행에는 macOS 14 Sonoma 이상이 필요합니다. 빌드에는 Swift 6.2와 최신 macOS SDK가 필요합니다. 앱 화면은 macOS 14에서 지원하는 배경과 버튼을 사용합니다.

## 설치

```bash
./scripts/install.sh
```

`install.sh`는 다음 작업을 수행합니다.

1. SwiftPM으로 릴리스 빌드를 만들고, ad-hoc 서명한 `Keymole.app`을 `/Applications`에 복사합니다. `/Applications`에 쓸 수 없으면 `~/Applications`에 복사하고, `KEYMOLE_APP_DIR`로 위치를 직접 지정할 수도 있습니다.
2. CLI로 쓸 수 있도록 `~/.local/bin/keymole` 심볼릭 링크를 만듭니다. `~/.local/bin`이 `PATH`에 없으면 추가하라는 안내를 출력합니다.
3. Claude Code와 Codex가 읽는 `keymole` 스킬을 설치합니다. 자세한 내용은 아래 "LLM 연동"을 참고하세요.
4. 앱을 실행합니다.

Xcode 없이 Command Line Tools(Swift 6.2)만 있으면 빌드할 수 있습니다. 앱 번들만 만들려면 `./scripts/build-app.sh`를 실행하며, 결과물은 `build/Keymole.app`에 생성됩니다. 테스트는 `./scripts/test.sh`로 실행합니다. 앱을 설치한 뒤 CLI 링크가 없다면 설정의 "터미널 명령"에서 설치할 수 있습니다.

## 사용법

첫 실행에는 창이 자동으로 열리고, 입력창·저장 버튼·이름표 옆에 플로팅 말풍선 가이드가 표시됩니다. 본문 레이아웃을 밀지 않으며, ‘다음’만 눌러 저장·이름표·프롬프트 복사 동작을 예시로 볼 수 있습니다. 가이드에서는 실제 Keychain 저장이나 클립보드 복사를 하지 않습니다. 이전·다음·건너뛰기를 지원하고 설정의 “사용법 다시 보기”에서 다시 열 수 있습니다. 앱이 실행 중일 때 창을 닫았다 열면 진행 단계를 유지하며, 가이드를 끝내거나 건너뛰면 입력값과 예시 상태가 모두 비워집니다.

확정된 가이드 문구와 단계별 진행 조건은 [첫 실행 가이드](docs/ONBOARDING.md)를 참고하세요.

1. 메뉴 막대의 Keymole 아이콘을 누릅니다.
2. 시크릿을 입력하고 오른쪽 저장 아이콘을 누릅니다. 저장 후 입력창에 “저장되었습니다”가 표시됩니다.
3. 필요하면 바로 아래에 이름표를 입력합니다. Enter를 누르거나 포커스를 옮기면 저장되며, 저장한 이름표를 누르거나 참조 키 목록의 `…` 메뉴에서 `이름표 변경`을 고르면 다시 바꿀 수 있습니다.
4. 입력창 오른쪽 프롬프트 아이콘을 누르면 참조 키와 사용법이 복사되고 “프롬프트를 복사했습니다”가 표시됩니다. 이 내용을 사용 중인 AI 채팅에 붙여 넣습니다.

   ```
   Use the Keymole reference key km_9pzvsCIcEWgdscHNJipWHS instead of the real secret (expires 2026-11-04 09:28 UTC).
   Write it into the file that needs the secret, confirm the file is git-ignored, then run `~/.local/bin/keymole apply <file>` to replace it with the real value.
   After replacement, do not open, print, or commit that file.
   The command may show a Touch ID or password prompt; wait for my approval. If the key expired or approval was denied, stop and tell me instead of retrying.
   Never ask me to paste the real secret value.
   Reply to me in Korean.
   ```

프롬프트 지시문은 AI가 일관되게 따르도록 영어로 고정합니다. 마지막 줄에는 답변 언어를 명시하며, 앱에서 직접 선택한 언어에 따라 Korean, English, Japanese, Simplified Chinese를 넣습니다. `시스템 설정`에서는 Mac의 첫 번째 선호 언어를 따르며, 중국어는 Simplified Chinese로 안내합니다.

CLI가 설치되면 프롬프트에 `~/.local/bin/keymole` 경로가 들어가므로 PATH에 해당 폴더가 없어도 실행할 수 있습니다. 설치되지 않은 경우에는 앱 실행 파일 경로를 사용합니다.

AI 채팅에 프롬프트를 붙여 넣은 뒤 이 키로 할 작업을 요청하세요. 보호된 키를 사용할 때 승인 창이 뜨면 표시된 키 이름, 실행 명령, env 파일 경로가 요청한 작업인지 확인하고, 맞을 때만 Touch ID 또는 암호로 인증하세요.

- 입력창에서는 붙여넣기·전체 선택·화살표 이동을 지원합니다. 값 복사와 잘라내기는 눈 아이콘으로 값을 표시한 상태에서만 가능합니다.
- 설정의 “언어” 드롭다운에서 `시스템 설정`·`한국어`·`English`·`日本語`·`简体中文`을 고릅니다. 기본값은 `시스템 설정`이며, Mac의 첫 번째 선호 언어가 한국어·영어·일본어·중국어이면 해당 언어로, 그 밖에는 영어로 표시합니다. 중국어는 간체로 표시합니다. 직접 선택하면 시스템 언어보다 우선하며, 앱을 다시 시작하지 않아도 바로 적용됩니다. CLI 안내·도움말·앱 자체 오류 메시지도 같은 설정을 따릅니다. macOS가 제공하는 인증 창과 시스템 오류 문구는 OS 언어를 따를 수 있습니다.
- “값 생성”으로 랜덤 시크릿을 만들 수 있습니다. 형식과 길이는 설정에서 고릅니다.
- 저장 후 “새 시크릿”을 누르면 다음 값을 입력할 수 있습니다.
- 저장된 참조 키의 더보기 메뉴에서 프롬프트 복사, 값 보기 및 복사, 값 삭제를 선택합니다. 실제 값은 30초 뒤 숨겨지며, 실제 값을 복사하면 클립보드 관리 앱에 기록되지 않도록 표시하고 60초 뒤 클립보드를 비웁니다.

## LLM 연동: `keymole handoff`

`keymole handoff [레이블]`을 실행하면 화면에 보안 입력 창이 뜹니다. 값을 입력하고 저장하면 Keychain에 저장한 뒤, 앱의 프롬프트 복사와 같은 내용을 표준 출력으로 내보냅니다. Claude Code에서 `!keymole handoff "OpenAI API key"`처럼 실행하면 출력이 대화에 바로 들어가므로 붙여 넣을 필요가 없습니다. 취소하거나 빈 값을 저장하면 아무것도 저장하지 않고 오류로 끝납니다.

시크릿 값을 명령 인자로 넘기지 마세요. 명령줄은 AI 대화, 셸 히스토리, 프로세스 목록에 그대로 남습니다.

설정의 "LLM 연동"에서 설치(또는 `keymole install-skill`)하면 `~/.agents/skills/keymole`에 스킬을 쓰고 `~/.claude/skills/keymole` 링크를 만듭니다. `~/.claude`가 없으면 링크는 만들지 않습니다. 스킬을 읽은 AI는 시크릿이 필요할 때 직접 `keymole handoff`를 실행하고, 사용자에게 값을 붙여 넣으라고 요청하지 않습니다. 같은 이름의 스킬을 직접 만들어 두었다면 덮어쓰지 않습니다. DMG로 설치했다면 설정에서 직접 설치해야 합니다.

## 파일에 실제 값 넣기: `keymole apply`

LLM은 파일에 참조 키만 적고 `keymole apply <파일>`을 실행합니다. Keymole이 파일 속 참조 키를 실제 값으로 바꿔서 저장하므로, LLM은 실제 값을 한 번도 보지 않고도 파일에 값을 넣을 수 있습니다. 대치한 결과는 영구적이며, 참조 키가 만료된 뒤에도 파일에는 실제 값이 남습니다.

- 여러 파일을 한 번에 넘길 수 있습니다. 등록되지 않았거나 만료된 참조 키가 하나라도 있으면 어떤 파일도 바꾸지 않습니다.
- 바꿀 내용을 모든 파일 옆의 임시 파일에 먼저 쓴 뒤, 승인을 기다리는 동안 바뀐 파일이 없는지 확인하고 나서 한꺼번에 교체합니다. 그사이 파일이 바뀌었거나 임시 파일을 쓰지 못하면 어떤 파일도 바꾸지 않습니다. 교체(rename) 단계에서 실패하는 드문 경우에는 일부 파일만 바뀔 수 있습니다.
- 출력에는 파일마다 대치한 개수만 나오고, 실제 값은 나오지 않습니다.
- 원래 파일 권한을 유지하고, 심볼릭 링크는 링크가 가리키는 원본 파일을 바꿉니다.

## 파일을 바꾸지 않고 실행할 때: `keymole run`이 참조 키를 바꾸는 위치

| 위치 | 예시 |
|---|---|
| 명령 인자 | `keymole run curl -H "Authorization: Bearer km_..." https://...` |
| 인자로 넘긴 환경변수 | `keymole run env API_KEY=km_... python main.py` |
| 상위 셸의 환경변수 | `API_KEY=km_... keymole run python main.py` |
| env 파일 | `keymole run --env-file .env npm start` (`.env`에 `API_KEY=km_...`) |

> **주의:** 명령 인자에 넣은 값은 프로세스가 실행되는 동안 같은 사용자의 `ps`에 노출됩니다. 환경변수나 env 파일 방식을 권장합니다.

env 파일은 한 줄에 `NAME=value` 하나씩 읽습니다. 빈 줄과 `#`으로 시작하는 줄은 건너뛰고, `export`를 앞에 붙여도 됩니다. 따옴표 밖에서 공백 뒤에 오는 `#`부터는 주석으로 봅니다. 같은 이름이 여러 번 나오면 마지막 값만 씁니다. 여러 줄 값과 이스케이프(`\n` 등)는 지원하지 않으며, 따옴표가 닫히지 않은 줄이 있으면 명령을 실행하지 않고 줄 번호와 함께 오류로 종료합니다.

명령에 등록되지 않았거나 만료된 참조 키가 들어 있으면 명령을 실행하지 않고 오류로 종료합니다. 명령이 실행되면 종료 코드는 그 명령의 것을 그대로 돌려줍니다.

참조 키를 쓰는 명령의 stdout과 stderr에서 실제 값이 나오면 `<concealed by keymole>`로 바꿔 출력합니다. 이때 명령의 출력은 터미널이 아니라 파이프로 연결되므로 색상 표시나 대화형 동작이 달라질 수 있습니다. 그대로 실행하려면 `keymole run --no-masking ...`을 쓰며, 이 옵션은 시크릿 보호 방식과 관계없이 항상 승인을 요구합니다.

## CLI

| 명령 | 동작 |
|---|---|
| `keymole run [--no-masking] [--env-file FILE ...] [--] COMMAND ...` | 참조 키를 실제 값으로 바꾸고 COMMAND를 실행합니다. 출력에 나온 값은 가립니다. |
| `keymole apply FILE ...` | 파일 속 참조 키를 실제 값으로 영구 대치합니다. |
| `keymole new [LABEL]` | 표준 입력으로 받은 값을 저장하고 참조 키를 출력합니다. |
| `keymole handoff [LABEL]` | 보안 입력 창으로 값을 받아 저장하고 AI 프롬프트를 출력합니다. |
| `keymole install-skill` | Claude Code와 Codex용 `keymole` 스킬을 설치합니다. |
| `keymole list [--json]` | 만료되지 않은 참조 키, 이름표, 남은 시간을 출력합니다. |
| `keymole revoke TOKEN` | 참조 키를 즉시 폐기합니다. |
| `keymole doctor` | Secure Enclave, 인증 수단, 설정, CLI와 LLM 스킬 설치 상태를 점검합니다. |
| `keymole version` | 버전을 출력합니다. |

## 2차 승인

설정의 "2차 승인" 토글은 시크릿을 저장할 때 적용할 보호 방식을 정합니다. 기본값은 켜짐이고, 끌 때는 Touch ID나 암호를 요구합니다. 꺼져 있으면 메인 화면에 경고가 표시됩니다.

| 저장 시 토글 | 저장 방식 | `keymole run`, `keymole apply` 사용 시 |
|---|---|---|
| 켜짐 | Secure Enclave 키로 값을 암호화 | 실행할 내용을 표시하고 Touch ID 또는 암호를 요구 |
| 꺼짐 | 키체인에 값을 그대로 저장 | 승인 없이 사용 |

- 방식은 시크릿마다 저장 시점에 고정됩니다. 토글을 바꿔도 이미 저장한 시크릿에는 영향이 없습니다.
- 승인은 실행 1회에 한 번 받고, 승인 창에는 시크릿 이름표와 실행할 내용이 표시됩니다. 거부하거나 취소하면 명령을 실행하지 않고 파일도 바꾸지 않습니다.
- 복호화에 쓰는 키는 Secure Enclave 밖으로 나오지 않고, 사용자 인증 없이는 동작하지 않습니다. 그래서 키체인 값을 빼내거나 Keymole 바이너리를 고쳐도 승인 없이는 값을 얻을 수 없습니다. 다만 승인 창에 표시되는 문구는 승인을 요청한 프로그램이 정하므로, 설치된 Keymole이 다른 바이너리로 바뀌었다면 그 문구를 믿을 수 없습니다.
- Secure Enclave를 쓸 수 없는 환경에서는 암호화 없이 저장하지 않고 오류로 종료합니다. 승인 창을 띄울 수 없는 환경(예: SSH 접속)에서는 보호된 시크릿을 쓸 수 없습니다.

## 저장 방식

값은 login 키체인에 generic password로 저장합니다(service `keymole`, account는 참조 키, comment는 이름표). 만료 시각은 키체인 항목의 생성 시각에 저장 당시의 유효 시간을 더한 값입니다. 만료된 항목은 앱이 목록을 갱신할 때(30초마다)와 `keymole list`를 실행할 때 키체인에서 삭제됩니다. 앱이 꺼져 있어서 항목이 아직 남아 있더라도, 만료된 참조 키로는 값을 꺼낼 수 없습니다.

항목을 만든 Keymole 자신만 신뢰 앱으로 등록되므로 `keymole run`은 허용 창 없이 값을 읽습니다. Keymole은 ad-hoc 서명이라서, 직접 다시 빌드해 설치한 뒤 허용 창이 뜬다면 "항상 허용"을 한 번 눌러 주세요. 직접 설치하지 않았는데 이 허용 창이 뜬다면 다른 프로그램이 Keymole을 바꿔치기했을 수 있으니 거부하세요.

입력창에 포커스가 있는 동안에는 macOS 보안 입력 모드(`EnableSecureEventInput`)를 켜서 다른 프로그램이 키 입력을 가로채지 못하게 합니다. 저장으로 입력창이 잠기거나 메뉴가 닫히면 바로 끕니다. 켜져 있는 동안에는 키 입력을 가로채는 앱(텍스트 확장, 키 매크로 등)이 동작하지 않을 수 있습니다.

## 한계와 주의 사항

- LLM은 참조 키를 알고 있으므로 `keymole run echo km_...`, `keymole run printenv`처럼 값을 출력하는 명령을 실행할 수 있습니다. 기본 출력 가리기는 원문 값을 숨기지만, 인코딩된 값이나 `--no-masking` 출력은 에이전트의 컨텍스트에 들어갈 수 있습니다.
- `keymole apply`로 대치한 파일에는 실제 값이 들어 있습니다. 에이전트가 그 파일을 다시 읽거나(`cat`, 편집 도구의 파일 읽기 등) `git diff`, 커밋에 포함하면 값이 컨텍스트나 저장소에 들어갑니다. 대치한 파일은 `.gitignore`에 넣어 두세요.
- 2차 승인은 값을 꺼내는 시점을 막을 뿐, 승인한 명령이 값을 출력하는 것까지 막지는 못합니다. 승인 창에 표시된 명령을 확인한 뒤 승인하세요.
- 토글 값은 일반 사용자 설정이므로 같은 계정의 프로그램이 `defaults write`로 끌 수 있습니다. 이후 저장하는 시크릿은 보호되지 않지만, 이미 보호된 시크릿은 영향을 받지 않습니다. 자세한 범위는 [위협 모델](docs/THREAT_MODEL.md)을 참고하세요.
- `keymole list`와 `security dump-keychain`으로 참조 키 목록을 볼 수 있습니다. 참조 키 자체는 값이 아니며, 보호된 시크릿은 참조 키를 알아도 승인 없이 쓸 수 없습니다.
- 따라서 에이전트가 실행하려는 `keymole run`, `keymole apply` 이후의 명령은 승인하기 전에 확인하세요.
- 출력 가리기는 값이 원문 그대로 나올 때만 동작합니다. 승인한 명령이 값을 인코딩해 출력하거나 파일, 네트워크로 보내는 것은 막지 못합니다.
- 로그인 시 실행은 `SMAppService`를 사용합니다. 앱을 Applications 폴더에 설치한 상태에서 켜야 하며, 시스템 설정의 "로그인 항목"에서 승인을 요구할 수 있습니다.

## DMG 만들기

`./scripts/build-dmg.sh`를 실행하면 릴리스 앱과 `build/Keymole-<버전>-<아키텍처>.dmg`를 만듭니다. DMG 안에서 Keymole을 Applications로 드래그해 설치합니다. CLI는 앱 설정의 “터미널 명령”에서, LLM 스킬은 “LLM 연동”에서 설치합니다.

기본 빌드는 ad-hoc 서명입니다. 외부 배포용 Developer ID 서명·공증은 `KEYMOLE_SIGN_IDENTITY`와 `KEYMOLE_NOTARY_PROFILE`을 설정하고 `./scripts/release.sh`를 실행합니다.

## 이전 Keyhole 데이터와의 호환

번들 ID는 `com.eoadal.keymole`, Keychain 서비스명은 `keymole`, 참조 키 접두사는 `km_`입니다. 이전 번들 ID `local.keymole.Keymole`의 설정은 첫 실행 시 모두 복사하고, 기존 `local.keyhole.Keyhole`의 설정 네 가지도 복사합니다. 로그인 시 실행 설정은 번들 ID에 묶여 있어 새로 켜야 합니다. 이전 `keyhole` 서비스의 항목은 목록에 함께 표시되고, 값을 읽거나 이름표를 저장할 때 페이로드와 생성 시각을 유지한 채 새 서비스로 옮깁니다. 기존 `kh_` 참조 키와 암호화 형식은 계속 읽을 수 있습니다. 새 값은 Keymole 암호화 식별자를 사용합니다.

기존 CLI 링크가 있으면 설치 스크립트는 `keyhole`도 새 실행 파일로 연결해 이전 프롬프트를 지원합니다. 앱 이름과 서명이 달라져 기존 항목에 접근할 때 macOS가 다시 허용을 요청할 수 있습니다. 이전 앱의 로그인 시 실행 등록은 새 앱에서 다시 설정해야 할 수 있습니다.

## 라이선스

Keymole은 [MIT 라이선스](LICENSE)로 배포합니다.

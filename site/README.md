# Keymole 정적 사이트

영어는 `index.html`, 한국어는 `ko/index.html`, 일본어는 `ja/index.html`, 중국어 간체는 `zh/index.html`입니다. `style.css`, `demo.js`, `language.js`, `assets/`를 공유하며 빌드·외부 런타임 없이 동작합니다. 언어 전환과 자산은 상대 경로이며 canonical·hreflang·공유 메타는 `https://pthy.github.io/keymole/` 아래 각 언어 경로를 가리킵니다.

헤더의 언어 드롭다운은 현재 언어를 표시하고 네 언어로 이동합니다. 클릭·키보드로 열며 바깥 클릭, Esc 또는 포커스 이탈로 닫힙니다. JavaScript가 꺼져 있어도 기본 열기·언어 이동은 가능합니다. 본문과 공유 메타데이터는 각 HTML에, 데모 상태 문구는 `demo.js`의 언어별 사전에 있습니다.

## 로컬 확인

저장소 루트에서 실행합니다. 종료는 Ctrl-C입니다.

```sh
preview=$(mktemp -d)
ln -s "$PWD/site" "$preview/keymole"
python3 -m http.server 8000 --bind 127.0.0.1 --directory "$preview"
```

`http://127.0.0.1:8000/keymole/`, `/keymole/ko/`, `/keymole/ja/`, `/keymole/zh/`를 확인합니다.

사이트는 밝은 회색 바탕과 큰 제품 데모를 사용합니다. 글꼴은 로컬 Schibsted Grotesk와 시스템 한국어 글꼴이며 외부 런타임·폰트 요청이 없습니다.

The landing uses a light gray canvas and a large product demonstration. Schibsted Grotesk is self-hosted, with system fonts for Korean. No external runtime or font requests are required.

## 데모

저장 → 붙여넣기 → 사용 승인 → 설정 적용, 네 장면을 약 13.6초 주기로 자동 반복합니다. 한 번에 창 하나를 왼쪽에 표시하고, 오른쪽에 제목과 두 문장 설명을 배치합니다. 모바일에서는 위아래로 쌓습니다. 저장 장면은 마스킹된 입력과 이름표를 타이핑한 뒤 복사 버튼을 누릅니다. 다음 채팅 창에서 ⌘V로 프롬프트와 참조 키를 한 번에 붙여넣습니다. 승인 다음에는 Keymole이 Keychain에서 값을 읽어 .env에 적용하는 결과를 보여 줍니다. 하단 단계 레일과 재생 버튼은 없습니다. 화면 밖이나 숨김 탭에서는 재생을 멈춥니다. JS 비활성·모션 감소 설정에서는 완료된 네 장면을 세로로 나열합니다. 실제 Keychain·클립보드·시크릿은 사용하지 않습니다.

Four scenes loop automatically in about 13.6 seconds: save, paste, approve use, and apply to a file. Each scene shows one animated window on the left and a heading with two explanatory sentences on the right. On mobile, these stack vertically. Masked input and a label are typed in the save scene, followed by copy confirmation. The next scene shows only the AI chat window, with ⌘V pasting the entire prompt and reference. After approval, Keymole reads the value from Keychain and applies it to .env. There are no playback controls or step rails. Rendering stops offscreen and in hidden tabs. With JavaScript disabled or reduced motion enabled, all four completed scenes appear vertically. The demo uses no real secrets, Keychain access, or clipboard writes.

CSS·JS의 내용이 바뀌면 네 언어 HTML의 자원 URL에 있는 v 쿼리 값을 해당 파일 SHA-256의 앞 12자리로 함께 갱신하세요. HTML 주소에만 버전을 붙여서는 이전 자원 캐시와 새 마크업의 조합을 막을 수 없습니다.

데모 UI는 저장·참조 키 붙여 넣기·승인·파일 적용을 간추린 설명용 화면이며, 마스킹된 키·참조 키·파일 값·경로는 가상 예시입니다. 입력란 오른쪽 한 아이콘이 시크릿 저장에서 프롬프트 복사로 바뀌는 실제 앱의 조작 위치를 따릅니다. 승인 조건과 apply 이후 평문 잔존 한계는 양쪽 페이지의 한계 섹션에 명시합니다.

본문의 연결도는 원문이 Keychain으로, 참조 키가 AI 채팅으로 가는 경로를 나눠 보여 줍니다. 승인 확인 그림은 사용자가 확인할 시크릿 이름·명령·파일을 표시하는 예시이며, 자동 정책 검사나 모든 유출 차단을 뜻하지 않습니다. 연결선과 확인 표시는 화면 안에서만 반복하며 모션 감소 설정에서는 정적으로 표시합니다.

메인 데모의 참조 전달 장면에서는 복사 버튼 확인 뒤 ⌘V 키가 눌리고 참조 프롬프트가 한 번에 붙여넣어집니다. 아래 연결도는 경로 이동만 표시합니다. 실제 클립보드에는 접근하지 않습니다.

The routing diagram separates secret storage in Keychain from references sent to AI chat. The approval illustration shows the secret name, command, and target file for the user to review; it does not represent automatic policy checks or prevention of every leak. Diagram motion runs only onscreen and becomes static with reduced motion.

In the main demo’s share scene, copy confirmation is followed by a ⌘V key press and the entire reference prompt appearing at once. The lower diagram only illustrates routing. The demo does not access the real clipboard.

## 배포

### DMG 다운로드 계약

현재 헤더·히어로 버튼은 소스 설치 섹션(`#install`)으로 연결됩니다. 릴리스 다운로드는 칩 선택 없이 유니버설 DMG 하나를 사용합니다.

`Keymole.dmg` 게시 후 저장소 루트에서 `python3 site/set-install-mode.py dmg`를 실행하면 네 언어의 헤더·히어로 문구와 링크가 함께 복원되며, `source`로 실행하면 소스 설치 안내로 돌아갑니다.

- `https://github.com/PTHy/keymole/releases/latest/download/Keymole.dmg`

`scripts/build-app.sh`는 arm64와 x86_64를 합치고, `scripts/build-dmg.sh`는 버전 파일과 동일한 `build/Keymole.dmg` 복사본을 만듭니다. `scripts/release.sh`의 서명·공증 흐름을 완료한 뒤 `Keymole.dmg`를 릴리스에 첨부하세요. 게시 전에는 링크가 404를 반환하며 랜딩은 공증 완료를 주장하지 않습니다. Intel 실기 실행은 아직 검증하지 않았습니다.

The download uses one universal DMG without a chip selector. The build script combines arm64 and x86_64; packaging produces both a versioned file and an identical `build/Keymole.dmg` copy. Complete the signing and notarization flow in `scripts/release.sh`, then attach `Keymole.dmg` to the release. The link returns 404 until published; the landing page does not claim completed notarization. Execution on Intel hardware has not yet been verified.

`.github/workflows/pages.yml`은 빌드 없이 `site/`를 업로드합니다. main의 site 변경 또는 수동 실행이 배포를 시작합니다. 공개 전에 배포 대상 main에 handoff 기능이 포함됐는지 별도로 확인하세요.

구독 폼·설정·전송 스크립트는 제거했습니다. 시안 소스·React 의존성·촬영 도구·검증 캡처는 배포 폴더에 포함하지 않습니다.

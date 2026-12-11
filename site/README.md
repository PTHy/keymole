# Keymole 정적 사이트

영어는 `index.html`, 한국어는 `ko/index.html`입니다. `style.css`, `demo.js`, `assets/`를 공유하며 빌드·외부 런타임 없이 동작합니다. 언어 전환과 자산은 상대 경로, canonical·hreflang·공유 메타는 `https://pthy.github.io/keymole/`와 `/ko/` 기준입니다.

## 로컬 확인

저장소 루트에서 실행합니다. 종료는 Ctrl-C입니다.

```sh
preview=$(mktemp -d)
ln -s "$PWD/site" "$preview/keymole"
python3 -m http.server 8000 --bind 127.0.0.1 --directory "$preview"
```

`http://127.0.0.1:8000/keymole/`와 `/keymole/ko/`를 확인합니다.

히어로의 잉크 배경은 외부 요청 없이 1/4 해상도 WebGL로 최대 30fps로 그리며, 화면 밖·숨김 탭·모션 감소 설정에서는 멈추고 JS·WebGL 미지원 또는 컨텍스트 손실 시 정적 SVG로 표시합니다.

## 데모

저장 → 붙여 넣기 → 승인 예시이며 실제 Keychain·클립보드·시크릿을 사용하지 않습니다. 데모 높이에 더한 90svh의 기본 페이지 스크롤에 따라 상태가 연속적으로 바뀌고 역방향도 동일하게 복원됩니다. 설명과 파일 값은 고정 높이 안에서 짧게 전환되며, 스크롤을 멈춰도 온전한 한 상태로 정착합니다. JS 비활성·모션 감소 설정에서는 세 단계를 세로로 나열합니다. 폭 600px 이하·높이 820px 이하에서는 글자 크기를 유지하고 여백과 카드 높이를 줄입니다. 높이 660px 이하에서는 설명 슬롯과 여백을 더 줄이고, 모바일 채팅의 부가 설명을 숨겨 요청·승인·파일 결과가 화면 안에 들어오게 합니다.

CSS·JS의 내용이 바뀌면 두 HTML의 자원 URL에 있는 v 쿼리 값을 해당 파일 SHA-256의 앞 12자리로 함께 갱신하세요. HTML 주소에만 버전을 붙여서는 이전 자원 캐시와 새 마크업의 조합을 막을 수 없습니다.

데모 UI는 저장·참조 키 붙여 넣기·승인 결과를 간추린 설명용 화면이며, 마스킹된 키·참조 키·파일 값·경로는 가상 예시입니다. 입력란 오른쪽 한 아이콘이 시크릿 저장에서 프롬프트 복사로 바뀌는 실제 앱의 조작 위치를 따릅니다. 승인 조건과 apply 이후 평문 잔존 한계는 양쪽 페이지의 한계 섹션에 명시합니다.

## 배포

### DMG 다운로드 계약

현재 헤더·히어로 버튼은 소스 설치 섹션(`#install`)으로 연결됩니다. 릴리스 다운로드는 칩 선택 없이 유니버설 DMG 하나를 사용합니다.

`Keymole.dmg` 게시 후 저장소 루트에서 `python3 site/set-install-mode.py dmg`를 실행하면 두 언어의 헤더·히어로 문구와 링크가 함께 복원되며, `source`로 실행하면 소스 설치 안내로 돌아갑니다.

- `https://github.com/PTHy/keymole/releases/latest/download/Keymole.dmg`

`scripts/build-app.sh`는 arm64와 x86_64를 합치고, `scripts/build-dmg.sh`는 버전 파일과 동일한 `build/Keymole.dmg` 복사본을 만듭니다. `scripts/release.sh`의 서명·공증 흐름을 완료한 뒤 `Keymole.dmg`를 릴리스에 첨부하세요. 게시 전에는 링크가 404를 반환하며 랜딩은 공증 완료를 주장하지 않습니다. Intel 실기 실행은 아직 검증하지 않았습니다.

The download uses one universal DMG without a chip selector. The build script combines arm64 and x86_64; packaging produces both a versioned file and an identical `build/Keymole.dmg` copy. Complete the signing and notarization flow in `scripts/release.sh`, then attach `Keymole.dmg` to the release. The link returns 404 until published; the landing page does not claim completed notarization. Execution on Intel hardware has not yet been verified.

`.github/workflows/pages.yml`은 빌드 없이 `site/`를 업로드합니다. main의 site 변경 또는 수동 실행이 배포를 시작합니다. 공개 전에 배포 대상 main에 handoff 기능이 포함됐는지 별도로 확인하세요.

구독 폼·설정·전송 스크립트는 제거했습니다. 시안 소스·React 의존성·촬영 도구·검증 캡처는 배포 폴더에 포함하지 않습니다.

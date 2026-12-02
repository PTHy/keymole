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

## 데모

붙여 넣기 → 저장 → 승인 예시이며 실제 Keychain·클립보드·시크릿을 사용하지 않습니다. 완료 시 멈추고 ‘다시 보기’로 재생합니다. hover·키보드 포커스·화면 밖·숨겨진 탭에서 자동 진행을 멈추며, 단계 선택 후 정지합니다. 명시적인 재생·다시 보기는 현재 hover·포커스 정지보다 우선하며, 포커스를 유지합니다. 새로운 hover·포커스 진입에서는 자동 정지를 다시 적용합니다. 수동 정지는 hover 해제 후에도 유지됩니다. JS 비활성·외부 스크립트 실패·모션 감소 설정에서는 정지 요약을 표시합니다.

영문 보안 입력 문구는 `HandoffDialog.swift`의 영어 UI와 일치합니다. handoff stdout은 생략 표시가 있는 발췌이며 참조 키·경로는 가상 예시입니다. 승인 조건과 apply 이후 평문 잔존 한계는 양쪽 페이지에 명시합니다.

## 배포

### DMG 다운로드 계약

히어로의 칩 선택은 자동 감지를 사용하지 않으며 Apple Silicon을 기본 선택으로 표시합니다. JavaScript 없이도 두 칩을 선택할 수 있습니다. 다운로드 주소는 다음으로 고정합니다.

- Apple Silicon: `https://github.com/PTHy/keymole/releases/latest/download/Keymole-arm64.dmg`
- Intel: `https://github.com/PTHy/keymole/releases/latest/download/Keymole-x86_64.dmg`

릴리스에 두 파일이 올라오기 전에는 404가 반환됩니다. 랜딩은 이 응답을 숨기거나 대체 파일을 제공하지 않으며 공증 완료를 주장하지 않습니다. `scripts/build-dmg.sh`는 현재 `Keymole-<버전>-<arch>.dmg`를 만들고 빌드 머신 아키텍처만 지원하므로, 배포 담당자가 각 아키텍처에서 빌드·서명·공증을 검증한 뒤 위 고정 파일명으로 릴리스에 첨부해야 합니다.

The chip selector defaults to Apple Silicon without detecting the visitor’s hardware and works without JavaScript. Release assets must use the fixed names `Keymole-arm64.dmg` and `Keymole-x86_64.dmg` at the URLs above. Links return 404 until those assets are published; the site neither hides that response nor claims notarization is complete. The current packaging script produces `Keymole-<version>-<arch>.dmg` for the build machine’s architecture. Release maintainers must build, sign, verify notarization for each architecture, and attach both assets under the fixed names.

`.github/workflows/pages.yml`은 빌드 없이 `site/`를 업로드합니다. main의 site 변경 또는 수동 실행이 배포를 시작합니다. 공개 전에 배포 대상 main에 handoff 기능이 포함됐는지 별도로 확인하세요.

구독 폼·설정·전송 스크립트는 제거했습니다. 시안 소스·React 의존성·촬영 도구·검증 캡처는 배포 폴더에 포함하지 않습니다.

# macOS 배포 준비

[English](RELEASE_CHECKLIST.en.md)

## Git과 민감 정보

새 clone이나 개발 환경에서 저장소 루트에서 실행합니다.

```sh
python3 scripts/setup-git-safety.py
python3 scripts/check-secrets.py --staged
python3 scripts/test-git-safety.py
```

설정은 모든 작업 트리가 공유하는 Git 메타데이터에 설치됩니다. 기존 Git 훅이나 수정된 훅은 자동으로 덮어쓰지 않습니다. 커밋 전에는 Git 인덱스 전체를, 푸시 전에는 인덱스와 새 커밋을 검사합니다. 검사기가 없거나 다운로드·검사가 실패하면 진행을 막습니다. 원본 값이나 문맥을 로그에 출력하지 않습니다.

`.env` 파일, 서명 키·인증서, 인증 프로필, 빌드 결과, 로컬 에이전트 자료와 캡처는 Git에서 제외합니다. `.gitignore`는 이미 게시한 이력의 값을 지우지 않습니다. 실제 키가 이력에 들어갔다면 먼저 폐기·재발급해야 합니다. 패턴 기반 검사와 GitHub 푸시 보호는 보조 수단이며, 임의의 모든 비밀이나 고의적인 우회를 완전히 막지는 못합니다.

## 빌드 검증

```sh
./scripts/test.sh
./scripts/build-app.sh
lipo -archs build/Keymole.app/Contents/MacOS/Keymole
codesign --verify --deep --strict build/Keymole.app
./scripts/build-dmg.sh --skip-build
```

앱과 DMG는 `build/`에 생성됩니다. arm64와 x86_64 슬라이스를 모두 확인합니다. 서명 식별자가 없으면 ad-hoc 서명이며, 외부 배포용 Developer ID 서명이나 공증 완료를 의미하지 않습니다. Intel 실기 실행은 별도 검증 대상입니다.

## Developer ID 서명과 공증

1. Apple Developer Program 가입·결제 후 멤버십 승인을 확인합니다.
2. 이 Mac에 개인 키가 포함된 Developer ID Application 인증서를 준비합니다. 개인 키와 내보낸 인증서를 저장소에 넣지 않습니다.
3. `KEYMOLE_SIGN_IDENTITY`에는 사용할 인증서 이름을, `KEYMOLE_NOTARY_PROFILE`에는 Keychain에 저장한 notarytool 프로필 이름을 설정합니다. 실제 인증 정보는 Keychain에서 관리하며 코드·문서·명령 인자로 비밀번호나 API 개인 키를 전달하지 않습니다.
4. `./scripts/release.sh`를 실행합니다. 테스트, 유니버설 빌드, 앱 공증·staple, Gatekeeper 검사와 DMG 생성을 수행합니다.
5. 공증·설치·실행을 확인한 뒤 GitHub Release에 `build/Keymole.dmg`를 첨부합니다. 릴리스 버전·태그는 게시 직전에 실제 기존 릴리스와 대조합니다.
6. 공개 DMG 링크를 확인한 뒤 `python3 site/set-install-mode.py dmg`로 네 언어의 설치 링크를 바꿉니다. 그 전에는 소스 설치 링크를 유지합니다.

현재 스크립트는 앱을 공증하고 staple한 뒤 그 앱을 포함하는 DMG를 만듭니다. Developer ID가 준비되기 전의 개발용 DMG를 최종 배포 파일로 올리지 마세요.

참고: [Apple 가입 요건](https://developer.apple.com/programs/enroll/), [GitHub 저장소 보안 설정](https://docs.github.com/en/rest/repos/repos#update-a-repository).

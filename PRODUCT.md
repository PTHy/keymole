# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

Mac에서 Claude Code·Codex 등 AI 코딩 도구에 시크릿(API 키·토큰·비밀번호 등)을 전달하는 개발자. 원문 대신 참조 키로 작업을 맡기는 것이 핵심 메시지다. 사용자 확인: 2026-12-11.

## Product Purpose

Keymole은 macOS 메뉴 막대 앱과 CLI다. 시크릿은 Keychain에 저장하고 AI 대화에는 `km_` 참조 키와 사용 지침을 전달한다.

## Operating Context

개발자가 앱 또는 `keymole handoff`로 값을 저장한다. AI는 참조 키를 이용해 CLI로 명령을 실행하거나 파일의 값을 대치한다. 저장과 프롬프트 복사는 별도 동작이다.

## Capabilities and Constraints

- macOS 14 이상. 소스 빌드에는 Swift 6.2와 최신 macOS SDK가 필요하다.
- 기본으로 켜진 2차 승인은 Secure Enclave 키로 값을 암호화하며 사용 시 사용자 인증을 요구한다. 비보호 저장은 이 추가 보호를 제공하지 않는다.
- `apply`는 파일에 평문을 남긴다. `run` 출력 가리기는 정확히 일치하는 값에만 적용된다. 승인한 명령의 파일·네트워크 전송을 차단하지 않는다.
- 참조 키 유효 시간은 1·7·30일이며 폐기를 지원한다.
- 사이트는 빌드 없는 정적 HTML/CSS/JavaScript다. 영문 `/`와 한국어 `/ko/`가 공유 자산을 사용한다.
- 공개 DMG와 공증 상태는 unverified. 확인 전 소스 설치 안내를 사용한다. 확인 방법은 실제 릴리스 자산과 서명·공증 검증이다.

## Brand Commitments

제품명 Keymole과 실제 두더지 앱 아이콘을 유지한다. 기존 랜딩의 시각 구성은 전면 교체할 수 있다.

## Evidence on Hand

`README.md`, `README.en.md`, `docs/THREAT_MODEL.md`, `docs/THREAT_MODEL.en.md`, 앱 소스와 `Resources/Keymole.png`. 랜딩의 가상 사용 예시는 실제 앱 캡처로 제시하지 않는다. 고객 후기·사용자 수·성능 수치는 제공되지 않았다.

## Product Principles

- 참조 키와 원문 값의 차이를 구체적으로 보여 준다.
- 사용자의 승인 경계와 승인 이후의 한계를 함께 설명한다.
- 검증되지 않은 배포·보안 보장을 주장하지 않는다.
- 한국어와 영어에서 같은 제품 사실과 사용 경로를 제공한다.

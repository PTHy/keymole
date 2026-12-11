---
version: 1
slug: "site-index-html"
primary_target: "site/index.html"
related_targets: ["site/ko/index.html"]
---

# Keymole landing

Mode: Persuade. 영문 / 및 한국어 /ko/. AI 코딩 도구에 키를 전달하는 Mac 개발자가 대상이다. 핵심 행동은 소스 설치 안내로 이동하는 것이다.

## Direction contract

THESIS: 짧은 서비스 소개와 큰 동작 예시로 참조 전달과 원문 사용을 구분한다. 실물 봉투·산업 태그 등 초기 시안은 사용자 피드백으로 폐기했다.
OWN-WORLD: Tether를 직접 확인한 뒤 사용자 요청으로 확정한 밝은 회색 배경, 흰 제품 UI, 짙은 산세리프, 제한된 슬레이트 블루.
STORY: 저장 → 참조 전달 → 사용 승인 과정을 이해하고 소스 설치로 이동한다. apply의 평문 파일과 출력 가리기의 한계를 함께 명시한다.
FIRST VIEWPORT: 로고와 간단한 메뉴 아래 제목·설명·설치 행동, 그 아래 가로로 큰 데모. 저장·붙여넣기·사용 승인·설정 적용을 네 장면으로 나누고 각 동작 옆에 제목과 두 문장 설명을 표시한다. 한 번에 왼쪽 창 하나와 오른쪽 설명만 보여 준다. 앱 저장·복사 → AI 채팅 붙여넣기 → 인증 창 승인 → .env 적용 창 순서이며, 창 두 개를 병렬로 배치하지 않는다. 저장 입력은 타이핑하고, 복사 확인과 ⌘V 뒤에는 참조 프롬프트 전체가 한 번에 나타난다. 승인 뒤 Keymole이 값을 .env에 적용한다. 사용자가 일시정지·재생 버튼과 하단 단계 레일·설명 문구를 제거하도록 요청했다. 데모는 이전보다 1.5배 빠르게 약13.6초 주기로 반복한다. 본문 첫 섹션에는 사용자 제공 Tether 캡처를 기준으로 원문→Keymole→Keychain/참조→AI 경로와 사용자 승인 확인 내용을 두 그림으로 보여 준다. 동작 줄이기와 JS 비활성에서는 완료 상태를 세로로 보여 준다.
FORM: seed: none (pinned). 사용자: “큰 데모가 좋은거같고, 타이핑하는거 좀 애니메이션으로 이쁘게, 애니메이션 각각 단계별로 나눠서 ... 자동으로 계속 재생”. 사용자 선택은 실제 움직이는 A 시안(.impeccable/previews/a.html)이므로 이번 작업은 정지 이미지 comp가 아닌 승인된 브라우저 시안을 기반으로 한다. 프로젝트의 buildPath 기본값은 변경하지 않는다.
FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance.

확정: 배포 페이지 전면 교체, 한·영 동등한 내용, macOS14+, 소스 설치 CTA. 미검증 DMG·공증·통계·후기를 주장하지 않는다. 프론트엔드 예시는 실제 앱 캡처가 아니다.

카피 원칙(사용자 추가 확정): 핵심 메커니즘과 설치에 집중한다. 중복 설명과 구현 세부는 제거하고, 보안 섹션은 승인된 A안에 따라 Keychain 보관·보호된 키 사용 승인 두 항목을 보여 주고, 구분선 아래 평문 잔존과 승인 후 저장·전송 한계를 짧게 명시하며 GitHub 보안 문서로 연결한다. 별도 카피 에이전트가 한영 제품 사실과 축약 문구를 검토했다.

# 정적 자산 / Static assets

- `logo.png`: `Resources/Keymole.png`를 168×168로 축소한 기존 로고입니다. 원본 픽셀을 유지하며 헤더·메뉴 막대 예시에 사용합니다. Existing logo downsampled from the original app icon; pixels are unchanged.
- `guardian-mole.png`: `Resources/Keymole.png`의 1254×1254 기존 사본입니다. 현재 랜딩에서는 사용하지 않으며 픽셀은 유지합니다. Existing full-size icon copy, currently unused by the landing.
- `favicon-16.png`, `favicon.png`, `favicon-48.png`, `apple-touch-icon.png`: 16·32·48·180px 기존 아이콘입니다. 종이색(`#f5f6f1`) 배경에 원본 앱 아이콘을 합성한 픽셀을 유지합니다. Existing icons preserve the original artwork and background composition.
- `share-en.png`, `share-ko.png`, `share-ja.png`, `share-zh.png`: 새 랜딩의 제목과 앱 아이콘을 1200×630으로 로컬 Chromium에서 렌더한 공유 카드입니다. 밝은 회색 바탕과 로컬 Schibsted Grotesk를 사용합니다. Social cards rendered locally from authored HTML; no image generation or external runtime.
- 기존 PNG에는 출처 메타데이터를 추가했으며 공유 카드에는 로컬 제작 출처를 기록했습니다. Pixel-preserving provenance metadata was added to existing PNGs; social cards carry their local rendering origin.
- `fonts/schibsted-regular.ttf`, `fonts/schibsted-semibold.ttf`: Google Fonts에서 받은 Schibsted Grotesk 400·600입니다. `fonts/OFL.txt`의 SIL Open Font License를 따릅니다. Self-hosted fonts, with their license included; Korean falls back to system fonts.

공유 제목을 변경하면 네 언어 공유 카드와 HTML의 공유 메타데이터를 함께 갱신하세요. CSS·JS URL의 버전은 해당 파일 SHA-256 앞 12자리입니다.

Update all four social cards and HTML metadata when the headline changes. Shared CSS and JavaScript URLs use the first 12 characters of their SHA-256 hashes.

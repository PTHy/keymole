# Keymole 정적 사이트

영어 진입점은 `index.html`, 한국어는 `ko/index.html`입니다. 저장소 루트에서 `python3 -m http.server --directory site 8000`을 실행하고 브라우저에서 `http://localhost:8000/`을 엽니다.

GitHub Pages에서는 Pages 배포 아티팩트의 루트에 `site/`의 내용을 넣습니다. Vercel에서는 Root Directory를 `site`, Framework Preset을 Other로 선택하고 빌드 명령을 비워 둡니다. 모든 사이트 내부 경로는 상대 경로입니다.

## 이메일 구독 연결

기본값은 비활성입니다. 이메일 주소를 입력하거나 전송할 수 없습니다. 연결하려면 공개 HTML 폼을 지원하는 서비스의 HTTPS 수신 URL을 `config.js`의 `action`에 넣습니다. 두 언어가 같은 설정을 읽습니다. 이 파일은 공개되므로 인증 키나 서비스 비밀번호를 넣지 마세요.

폼은 브라우저의 기본 POST 방식으로 `application/x-www-form-urlencoded` 형식의 `email` 필드를 보냅니다. 응답 화면과 확인 이메일은 서비스에서 설정하세요. 다른 필드나 서버 인증이 필요한 서비스는 그대로 연결할 수 없습니다. 설정 후 각 언어에서 테스트 주소로 제출하여 서비스의 확인 절차를 점검하세요. 빈 설정, 유효하지 않은 URL, HTTPS 이외 주소, JS 비활성 상태에서는 폼을 만들지 않습니다.

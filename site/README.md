# Keymole 정적 사이트

영어 진입점은 `index.html`, 한국어는 `ko/index.html`입니다. 저장소 루트에서 `python3 -m http.server --directory site 8000`을 실행하고 브라우저에서 `http://localhost:8000/`을 엽니다.

탐색과 정적 자산은 상대 경로를 사용하므로 `/keymole/` 하위 경로에서도 동작합니다.

## GitHub Pages 배포

공유 카드와 canonical, hreflang은 배포 기준 절대 주소를 사용합니다. 한영 공유 이미지는 assets/share-en.png와 assets/share-ko.png입니다. 배포 주소는 https://pthy.github.io/keymole/ 이며 한국어판은 https://pthy.github.io/keymole/ko/ 입니다.

1. GitHub Free 플랜에서는 Pages를 사용하려면 저장소를 public으로 전환해야 합니다.
2. 저장소의 Settings → Pages → Build and deployment에서 Source를 **GitHub Actions**로 지정합니다.
3. `.github/workflows/pages.yml`과 `site/`를 `main`에 반영하고 push합니다. `main` push에서 `site/**` 또는 워크플로 파일이 바뀌면 배포됩니다. 워크플로가 기본 브랜치에 있으면 Actions → Deploy to GitHub Pages → Run workflow에서 `main`을 선택해 수동 실행할 수도 있습니다.
4. Actions 실행이 성공하면 배포 주소에서 영어·한국어 페이지를 확인합니다.

워크플로는 빌드 없이 `site/`만 Pages 아티팩트로 업로드하고 단일 작업에서 배포합니다. 동시 배포는 한 번으로 제한하며 진행 중인 배포는 취소하지 않습니다. [공식 워크플로 안내](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages)

나중에 도메인을 연결하려면 Settings → Pages의 **Custom domain**에 구매한 도메인을 입력하고 Save를 누른 뒤, DNS 제공자에서 해당 도메인 유형에 맞는 레코드를 설정합니다. GitHub Actions 배포에서는 저장소에 `CNAME` 파일을 추가할 필요가 없습니다. 구체적인 DNS 값과 HTTPS 설정은 [공식 도메인 연결 안내](https://docs.github.com/en/pages/configuring-a-custom-domain-for-your-github-pages-site/managing-a-custom-domain-for-your-github-pages-site)를 따릅니다.

## 이메일 구독 연결

기본 화면은 GitHub 저장소의 Watch → Custom → Releases로 출시 알림을 받는 방법을 안내합니다. 이메일 폼은 숨겨져 있습니다. 연결하려면 공개 HTML 폼을 지원하는 서비스의 HTTPS 수신 URL을 `config.js`의 `action`에 넣습니다. 두 언어가 같은 설정을 읽습니다. 이 파일은 공개되므로 인증 키나 서비스 비밀번호를 넣지 마세요.

폼은 브라우저의 기본 POST 방식으로 `application/x-www-form-urlencoded` 형식의 `email` 필드를 보냅니다. 응답 화면과 확인 이메일은 서비스에서 설정하세요. 다른 필드나 서버 인증이 필요한 서비스는 그대로 연결할 수 없습니다. 설정 후 각 언어에서 테스트 주소로 제출하여 서비스의 확인 절차를 점검하세요. 빈 설정, 유효하지 않은 URL, HTTPS 이외 주소, JS 비활성 상태에서는 폼이 숨겨지며 GitHub 안내를 계속 사용할 수 있습니다.

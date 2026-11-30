# Show GN: Keymole – AI 채팅에 API 키를 붙여 넣지 않고 로컬 명령에 전달하기

> 게시용 초안 · 저장소 비공개, 공개 준비 중

코딩 에이전트에게 API 연동을 맡길 때 키를 채팅에 붙여 넣으면, 코드를 한 줄도 실행하기 전에 대화에 원문이 들어갑니다. Keymole은 키 입력을 Mac 메뉴 막대에서 받습니다. 저장 후 복사 버튼을 누르면 채팅에 붙일 참조 키(`km_…`)와 사용법이 클립보드에 들어갑니다.

기본 복사문은 `keymole apply .env`를 실행하도록 안내합니다. 파일에 참조만 남기려면 채팅에 보내기 전에 그 지시를 “`.env`에 `API_KEY=참조키`를 적고, `apply`는 실행하지 말고 `keymole run --env-file .env python3 app.py`로 실행해 줘”로 바꾸세요. Python 프로세스는 환경변수로 실제 키를 받습니다. 저장할 때 ‘2차 승인’을 켜면 복호화에 사용자 인증이 필요합니다. 끄고 저장한 항목은 키체인의 접근 제어로 보호합니다.

기본 출력 마스킹은 stdout과 stderr에서 원문과 정확히 일치하는 값만 가립니다. 승인한 프로그램은 키를 인코딩하거나 네트워크로 보낼 수 있습니다. 파일 자체에 값이 필요한 경우 쓰는 `keymole apply .env`는 평문을 영구 저장하며, 참조가 만료돼도 그 파일에는 키가 남습니다.

macOS 14 이상에서 동작하며 현재 설치 방법은 소스 빌드입니다. 빌드에는 Swift 6.2와 최신 macOS SDK가 필요합니다. [설치 안내](https://github.com/PTHy/keymole/blob/main/README.md) · [위협 모델](https://github.com/PTHy/keymole/blob/main/docs/THREAT_MODEL.md)

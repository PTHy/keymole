# Show GN: Keymole – AI 채팅에 API 키를 붙여 넣지 않고 로컬 명령에 전달하기

> 게시용 초안 · 저장소 비공개, 공개 준비 중

코딩 에이전트에게 API 연동을 맡길 때 키를 채팅에 붙여 넣으면, 코드를 한 줄도 실행하기 전에 대화에 원문이 들어갑니다. Keymole은 키 입력을 Mac 메뉴 막대에서 받습니다. 저장 후 복사 버튼을 누르면 채팅에 붙일 참조 키(`km_…`)와 사용법이 클립보드에 들어갑니다.

복사한 프롬프트를 그대로 붙여 넣으면 AI가 `.env`에 참조 키를 적고 `keymole apply .env`를 실행해 실제 값으로 바꿉니다. 파일에 실제 값을 남기고 싶지 않을 때는 AI에게 `keymole run --env-file .env python3 app.py`를 사용해 달라고 요청할 수도 있습니다. 이 방법은 파일에 참조를 남기고 Python 프로세스에 환경변수로 실제 키를 전달합니다. 저장할 때 ‘2차 승인’을 켜면 복호화에 사용자 인증이 필요합니다. 끄고 저장한 항목은 키체인의 접근 제어로 보호합니다.

`keymole run`의 기본 출력 마스킹은 stdout과 stderr에서 원문과 정확히 일치하는 값만 가립니다. 승인한 프로그램은 키를 인코딩하거나 네트워크로 보낼 수 있습니다. `keymole apply .env`는 평문을 영구 저장하며, 참조가 만료돼도 그 파일에는 키가 남습니다.

macOS 14 이상에서 동작하며 현재 설치 방법은 소스 빌드입니다. 빌드에는 Swift 6.2와 최신 macOS SDK가 필요합니다. [설치 안내](https://github.com/PTHy/keymole/blob/main/README.md) · [위협 모델](https://github.com/PTHy/keymole/blob/main/docs/THREAT_MODEL.md)

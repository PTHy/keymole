# LLM에게 API 키를 보여 주지 않고 쓰게 하는 방법

> 게시용 초안 · 저장소 비공개, 공개 준비 중

로컬 스크립트가 API 키를 요구할 때, 코딩 에이전트의 채팅창에 값을 붙여 넣으면 첫 요청이 실패해도 대화에는 이미 키가 들어 있다. 스크립트가 실제로 키를 읽는 곳은 환경변수인데, 왜 키가 채팅창까지 거쳐야 할까?

Keymole에서는 사용자가 Mac 메뉴 막대 앱에 값을 입력하고 저장한다. 앱은 `km_` 뒤에 무작위 영숫자 22자를 붙여 키체인 항목의 참조를 만든다. 복사 버튼은 별도 동작이다. 복사되는 프롬프트에는 참조, 만료 시각, CLI 사용법이 들어간다. 기본 프롬프트는 에이전트에게 참조를 파일에 적은 뒤 `keymole apply .env`를 실행하라고 지시한다. [RefStore.makeToken과 prompt](../../Sources/KeymoleCore/RefStore.swift)

## 스크립트가 환경변수를 읽는 경우

가령 `app.py`가 `API_KEY` 환경변수를 읽는다고 하자. 파일에 참조만 남기려면 프롬프트를 보내기 전에 파일 대치 지시를 “`.env`에 `API_KEY` 값으로 참조를 적어 줘. `apply`는 실행하지 말고 `keymole run --env-file .env python3 app.py`로 스크립트를 실행해 줘”로 바꾼다. 아래 참조는 형식을 보여 주기 위한 가상 값이므로 실제 사용 시에는 앱이 발급한 참조를 넣는다.

```dotenv
API_KEY=km_0123456789ABCDEFGHIJKL
```

```sh
keymole run --env-file .env python3 app.py
```

`CLI.run`은 env 파일의 값, 상속받은 환경변수의 값, 명령 인자에서 참조를 찾는다. 저장할 때 2차 승인을 켠 항목이 있으면 사용자 인증을 요청하고, 값을 해석한 뒤 자식 프로세스를 실행한다. 위 예제에서는 파일에 참조가 남고 Python의 `API_KEY`에만 실제 값이 전달된다. 2차 승인을 끄고 저장한 항목은 키체인 접근 제어에 의존하며 기본 실행 시 Keymole의 추가 인증을 거치지 않는다. [CLI.run과 approve](../../Sources/Keymole/CLI.swift)

스크립트가 실수로 키를 출력하면 어떻게 될까? 기본 실행에서는 stdout과 stderr를 각각 파이프로 읽어 원문의 UTF-8 바이트와 정확히 일치하는 부분을 `<concealed by keymole>`로 바꾼다. 한 번의 읽기가 값 중간에서 끊겨도 같은 스트림의 다음 조각과 이어 비교한다. 하지만 승인한 스크립트가 키를 인코딩해 출력하거나 네트워크로 전송할 수 있다. 승인 창에는 실행할 명령이 표시되므로, 위 예제라면 실제로 값을 받는 `app.py`의 내용도 확인해야 한다. [OutputMasker.process와 scan](../../Sources/KeymoleCore/OutputMasker.swift) · [위협 모델](../THREAT_MODEL.md)

## 프로그램이 파일에서만 키를 읽는 경우

`keymole apply .env`는 같은 참조를 찾아 실제 값으로 바꾼 뒤 **파일에 평문을 영구 저장한다**. 명령 출력에는 대치한 개수가 나오지만, 다음번에 에이전트가 파일을 열면 원문이 보인다. 이 경로를 쓸 때는 대상 파일이 Git 추적에서 제외됐는지 먼저 확인하고, 대치한 파일을 대화에 첨부하거나 에이전트에게 다시 읽히지 않아야 한다. [CLI.apply](../../Sources/Keymole/CLI.swift)

두 방식의 차이는 참조가 만료된 다음에도 남는다. 만료되면 Keymole은 다음 조회를 거절한다. 이미 실행 중인 프로그램에 넘긴 값이나 `apply`가 파일에 쓴 값은 그대로다. 참조 만료는 API 제공자에게 발급받은 키의 폐기와 별개의 작업이다. [RefStore.storedItem](../../Sources/KeymoleCore/RefStore.swift)
